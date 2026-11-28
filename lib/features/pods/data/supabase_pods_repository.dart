import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/pod.dart';
import '../domain/pod_draft.dart';
import '../domain/pod_failure.dart';
import '../domain/pods_repository.dart';

class SupabasePodsRepository implements PodsRepository {
  SupabasePodsRepository(this._client);

  final SupabaseClient _client;

  static const messageChangedEvent = 'message_changed';
  static const membersChangedEvent = 'members_changed';
  static const defaultDiscoverLimit = 20;
  static const defaultMessageLimit = 50;

  /// Private Realtime topic the pod triggers broadcast on.
  static String topicFor(String podId) => 'pod:$podId';

  Future<List<Map<String, dynamic>>> _rows(
    String fn, [
    Map<String, dynamic>? params,
  ]) async {
    final rows = await _client.rpc<List<dynamic>>(fn, params: params);
    return [for (final row in rows) row as Map<String, dynamic>];
  }

  @override
  Future<List<Pod>> fetchMyPods() => guardPodCall(
    () async => [for (final r in await _rows('get_my_pods')) podFromRow(r)],
  );

  @override
  Future<List<Pod>> discoverPods({
    String? query,
    PodCursor? before,
    int limit = defaultDiscoverLimit,
  }) => guardPodCall(() async {
    final rows = await _rows('discover_pods', {
      'p_query': query?.trim(),
      ...cursorParams(before),
      'p_limit': limit,
    });
    return [for (final r in rows) podFromRow(r)];
  });

  @override
  Future<Pod> fetchPod(String podId) => guardPodCall(() async {
    final rows = await _rows('get_pod', {'p_pod_id': podId});
    if (rows.isEmpty) throw const PodFailure(PodFailureType.notFound);
    return podFromRow(rows.first);
  });

  @override
  Future<String> createPod(PodDraft draft) => guardPodCall(
    () => _client.rpc<String>(
      'create_pod',
      params: {
        'p_name': draft.name.trim(),
        'p_description': draft.description.trim(),
        'p_visibility': draft.visibility.name,
      },
    ),
  );

  @override
  Future<void> updatePod(String podId, PodDraft draft) => guardPodCall(
    () => _client.rpc<void>(
      'update_pod',
      params: {
        'p_pod_id': podId,
        'p_name': draft.name.trim(),
        'p_description': draft.description.trim(),
      },
    ),
  );

  @override
  Future<void> joinPod(String podId) => guardPodCall(
    () => _client.rpc<void>('join_pod', params: {'p_pod_id': podId}),
  );

  @override
  Future<void> leavePod(String podId) => guardPodCall(
    () => _client.rpc<void>('leave_pod', params: {'p_pod_id': podId}),
  );

  @override
  Future<List<PodMember>> fetchMembers(String podId) => guardPodCall(
    () async => [
      for (final r in await _rows('get_pod_members', {'p_pod_id': podId}))
        memberFromRow(r),
    ],
  );

  @override
  Future<void> removeMember(String memberId) => guardPodCall(
    () => _client.rpc<void>(
      'remove_pod_member',
      params: {'p_member_id': memberId},
    ),
  );

  @override
  Future<void> setMemberRole(String memberId, PodRole role) => guardPodCall(
    () => _client.rpc<void>(
      'set_pod_member_role',
      params: {'p_member_id': memberId, 'p_role': role.name},
    ),
  );

  @override
  Future<void> invite(String podId, String email) => guardPodCall(
    () => _client.rpc<void>(
      'invite_to_pod',
      params: {'p_pod_id': podId, 'p_email': email.trim()},
    ),
  );

  @override
  Future<void> revokeInvite(String podId, String email) => guardPodCall(
    () => _client.rpc<void>(
      'revoke_pod_invite',
      params: {'p_pod_id': podId, 'p_email': email.trim()},
    ),
  );

  @override
  Future<List<PodInvite>> fetchMyInvites() => guardPodCall(
    () async => [
      for (final r in await _rows('get_my_pod_invites')) inviteFromRow(r),
    ],
  );

  @override
  Future<void> respondToInvite(String inviteId, {required bool accept}) =>
      guardPodCall(
        () => _client.rpc<void>(
          'respond_to_pod_invite',
          params: {'p_invite_id': inviteId, 'p_accept': accept},
        ),
      );

  @override
  Future<List<PodMessage>> fetchMessages(
    String podId, {
    PodCursor? before,
    int limit = defaultMessageLimit,
  }) => guardPodCall(() async {
    final rows = await _rows('get_pod_messages', {
      'p_pod_id': podId,
      ...cursorParams(before),
      'p_limit': limit,
    });
    return [for (final r in rows) messageFromRow(r)];
  });

  @override
  Future<PodMessage?> fetchMessage(String podId, String messageId) =>
      guardPodCall(() async {
        final rows = await _rows('get_pod_messages', {
          'p_pod_id': podId,
          'p_message_id': messageId,
        });
        return rows.isEmpty ? null : messageFromRow(rows.first);
      });

  @override
  Future<PodMessage> sendMessage(String podId, String body) =>
      guardPodCall(() async {
        final rows = await _rows('send_pod_message', {
          'p_pod_id': podId,
          'p_body': body.trim(),
        });
        return messageFromRow(rows.first);
      });

  @override
  Future<void> deleteMessage(String messageId) => guardPodCall(
    () => _client.rpc<void>(
      'delete_pod_message',
      params: {'p_message_id': messageId},
    ),
  );

  @override
  Stream<PodSignal> signals(String podId) {
    late final StreamController<PodSignal> controller;
    RealtimeChannel? channel;
    controller = StreamController<PodSignal>(
      onListen: () {
        channel = _client
            .channel(
              topicFor(podId),
              opts: const RealtimeChannelConfig(private: true),
            )
            .onBroadcast(
              event: messageChangedEvent,
              callback: (message) {
                final id = idFromBroadcast(message);
                if (id != null) controller.add(PodMessageChanged(id));
              },
            )
            .onBroadcast(
              event: membersChangedEvent,
              callback: (_) => controller.add(const PodMembersChanged()),
            )
            .subscribe((status, error) {
              if (status == RealtimeSubscribeStatus.subscribed) {
                controller.add(const PodResync());
              }
            });
      },
      onCancel: () async {
        final c = channel;
        channel = null;
        if (c != null) await _client.removeChannel(c);
      },
    );
    return controller.stream;
  }
}

/// Database broadcasts arrive either as the bare payload or wrapped in
/// `{payload: {...}}` depending on the client version.
String? idFromBroadcast(Map<String, dynamic> message) {
  final inner = message['payload'];
  final data = inner is Map ? inner : message;
  final id = data['id'];
  return id is String ? id : null;
}

Map<String, dynamic> cursorParams(PodCursor? before) => {
  'p_before_created_at': before?.createdAt.toUtc().toIso8601String(),
  'p_before_id': before?.id,
};

PodRole? _role(Object? value) => PodRole.values.asNameMap()[value];

PodVisibility _visibility(Object? value) =>
    PodVisibility.values.asNameMap()[value] ?? PodVisibility.private;

DateTime? _date(Object? value) =>
    value is String ? DateTime.parse(value) : null;

Pod podFromRow(Map<String, dynamic> row) => Pod(
  id: row['id'] as String,
  name: row['name'] as String,
  description: row['description'] as String?,
  visibility: _visibility(row['visibility']),
  memberCount: (row['member_count'] as num?)?.toInt() ?? 0,
  myRole: _role(row['my_role']),
  hasPendingInvite: row['has_pending_invite'] as bool? ?? false,
  isRemoved: row['is_removed'] as bool? ?? false,
  lastMessageAt: _date(row['last_message_at']),
  createdAt: DateTime.parse(row['created_at'] as String),
);

PodMember memberFromRow(Map<String, dynamic> row) => PodMember(
  id: row['member_id'] as String,
  displayName: row['display_name'] as String?,
  role: _role(row['role']) ?? PodRole.member,
  joinedAt: DateTime.parse(row['joined_at'] as String),
  isMe: row['is_me'] as bool? ?? false,
);

PodInvite inviteFromRow(Map<String, dynamic> row) => PodInvite(
  id: row['invite_id'] as String,
  podId: row['pod_id'] as String,
  podName: row['pod_name'] as String,
  podDescription: row['pod_description'] as String?,
  visibility: _visibility(row['visibility']),
  memberCount: (row['member_count'] as num?)?.toInt() ?? 0,
  invitedByDisplayName: row['invited_by_display_name'] as String?,
  createdAt: DateTime.parse(row['created_at'] as String),
);

PodMessage messageFromRow(Map<String, dynamic> row) => PodMessage(
  id: row['id'] as String,
  body: row['body'] as String?,
  authorDisplayName: row['author_display_name'] as String?,
  isMine: row['is_mine'] as bool? ?? false,
  isDeleted: row['is_deleted'] as bool? ?? false,
  createdAt: DateTime.parse(row['created_at'] as String),
);

/// Converts Supabase and network errors into [PodFailure]s.
Future<T> guardPodCall<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on PodFailure {
    rethrow;
  } on PostgrestException catch (e) {
    throw mapPodException(e);
  } on AuthException catch (e) {
    throw PodFailure(PodFailureType.notAuthenticated, debugMessage: e.message);
  } catch (e) {
    final text = '$e';
    final network =
        text.contains('SocketException') ||
        text.contains('ClientException') ||
        text.contains('Failed host lookup') ||
        text.contains('XMLHttpRequest');
    throw PodFailure(
      network ? PodFailureType.network : PodFailureType.unknown,
      debugMessage: text,
    );
  }
}

/// Maps the stable messages raised by the pod functions.
PodFailure mapPodException(PostgrestException e) {
  final type = switch (e.message) {
    'invalid_pod_name' => PodFailureType.invalidName,
    'pod_description_too_long' => PodFailureType.descriptionTooLong,
    'invalid_visibility' => PodFailureType.invalidVisibility,
    'invalid_message' => PodFailureType.invalidMessage,
    'invalid_email' => PodFailureType.invalidEmail,
    'invalid_role' => PodFailureType.invalidRole,
    'pod_not_found' => PodFailureType.notFound,
    'not_pod_member' => PodFailureType.notMember,
    'not_pod_admin' => PodFailureType.notAdmin,
    'not_allowed' => PodFailureType.notAllowed,
    'owner_cannot_leave' => PodFailureType.ownerCannotLeave,
    'removed_from_pod' => PodFailureType.removedFromPod,
    'pod_full' => PodFailureType.podFull,
    'member_not_found' => PodFailureType.memberNotFound,
    'invite_not_found' => PodFailureType.inviteNotFound,
    'message_not_found' => PodFailureType.messageNotFound,
    'not_authenticated' => PodFailureType.notAuthenticated,
    _ when e.code == '42501' => PodFailureType.notAuthenticated,
    _ => PodFailureType.unknown,
  };
  return PodFailure(type, debugMessage: '${e.code}: ${e.message}');
}
