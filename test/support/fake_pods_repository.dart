import 'dart:async';

import 'package:vasiti/features/pods/domain/pod.dart';
import 'package:vasiti/features/pods/domain/pod_draft.dart';
import 'package:vasiti/features/pods/domain/pod_failure.dart';
import 'package:vasiti/features/pods/domain/pod_rules.dart';
import 'package:vasiti/features/pods/domain/pods_repository.dart';

class _PodRow {
  _PodRow(
    this.id,
    this.name,
    this.description,
    this.visibility,
    this.createdAt,
  );

  final String id;
  String name;
  String? description;
  final PodVisibility visibility;
  final DateTime createdAt;
}

class _MemberRow {
  _MemberRow(this.id, this.podId, this.userId, this.role, this.joinedAt);

  final String id;
  final String podId;
  final String userId;
  PodRole role;
  final DateTime joinedAt;
  bool removed = false;
}

class _InviteRow {
  _InviteRow(this.id, this.podId, this.inviteeId, this.invitedBy, this.at);

  final String id;
  final String podId;
  final String inviteeId;
  final String invitedBy;
  final DateTime at;
  String status = 'pending';
}

class _MessageRow {
  _MessageRow(this.id, this.podId, this.authorId, this.body, this.createdAt);

  final String id;
  final String podId;
  final String authorId;
  String? body;
  final DateTime createdAt;
  bool deleted = false;
}

/// In-memory stand-in that applies the same membership, role, invite and
/// size rules as the database. User ids and emails stay inside.
class FakePodsRepository implements PodsRepository {
  FakePodsRepository({this.userId = 'user-1'});

  String userId;

  /// Registered accounts: email (lower case) -> user id.
  final accounts = <String, String>{'student@example.com': 'user-1'};
  final names = <String, String>{'user-1': 'Me'};

  final _pods = <_PodRow>[];
  final _members = <_MemberRow>[];
  final _invites = <_InviteRow>[];
  final _messages = <_MessageRow>[];
  final _signals = <String, StreamController<PodSignal>>{};
  final inviteCalls = <String>[];
  var _seq = 0;
  var _clock = DateTime.utc(2026, 11, 29, 9);

  PodFailure? readFailure;
  PodFailure? sendFailure;
  int maxMembers = PodRules.maxMembers;

  String _id(String prefix) => '$prefix-${++_seq}';
  DateTime _tick() => _clock = _clock.add(const Duration(minutes: 1));

  void addAccount(String email, String id, String name) {
    accounts[email.toLowerCase()] = id;
    names[id] = name;
  }

  /// Seeds a pod owned by [ownerId] and returns its id.
  String seedPod(
    String name, {
    PodVisibility visibility = PodVisibility.public,
    String ownerId = 'owner-1',
    String? description,
  }) {
    final id = _id('pod');
    _pods.add(_PodRow(id, name, description, visibility, _tick()));
    _members.add(_MemberRow(_id('m'), id, ownerId, PodRole.owner, _tick()));
    return id;
  }

  void seedMember(String podId, String uid, {PodRole role = PodRole.member}) =>
      _members.add(_MemberRow(_id('m'), podId, uid, role, _tick()));

  String seedInvite(String podId, String inviteeId, {String by = 'owner-1'}) {
    final id = _id('inv');
    _invites.add(_InviteRow(id, podId, inviteeId, by, _tick()));
    return id;
  }

  String seedMessage(String podId, String authorId, String body) {
    final id = _id('msg');
    _messages.add(_MessageRow(id, podId, authorId, body, _tick()));
    return id;
  }

  /// Removes [uid] as the database would after an owner or admin acts.
  void kick(String podId, String uid) => _current(podId, uid)?.removed = true;

  bool hasListener(String podId) => _signals[podId]?.hasListener ?? false;

  void emit(String podId, PodSignal signal) => _signals[podId]?.add(signal);

  int pendingInvites(String podId) =>
      _invites.where((i) => i.podId == podId && i.status == 'pending').length;

  _MemberRow? _current(String podId, String uid) => _members
      .where((m) => m.podId == podId && m.userId == uid && !m.removed)
      .firstOrNull;

  PodRole? _role(String podId) => _current(podId, userId)?.role;

  int _count(String podId) =>
      _members.where((m) => m.podId == podId && !m.removed).length;

  _PodRow _pod(String podId) {
    final pod = _pods.where((p) => p.id == podId).firstOrNull;
    if (pod == null) throw const PodFailure(PodFailureType.notFound);
    return pod;
  }

  void _requireMember(String podId) {
    if (_role(podId) == null) throw const PodFailure(PodFailureType.notMember);
  }

  PodRole _requireManager(String podId) {
    final role = _role(podId);
    if (role == null) throw const PodFailure(PodFailureType.notMember);
    if (!role.canManage) throw const PodFailure(PodFailureType.notAdmin);
    return role;
  }

  bool _invited(String podId) => _invites.any(
    (i) => i.podId == podId && i.inviteeId == userId && i.status == 'pending',
  );

  void _addMember(String podId) {
    if (_count(podId) >= maxMembers) {
      throw const PodFailure(PodFailureType.podFull);
    }
    final old = _members
        .where((m) => m.podId == podId && m.userId == userId)
        .firstOrNull;
    if (old != null) _members.remove(old);
    _members.add(_MemberRow(_id('m'), podId, userId, PodRole.member, _tick()));
  }

  Pod _view(_PodRow p) => Pod(
    id: p.id,
    name: p.name,
    description: p.description,
    visibility: p.visibility,
    memberCount: _count(p.id),
    myRole: _role(p.id),
    hasPendingInvite: _invited(p.id),
    isRemoved: _members.any(
      (m) => m.podId == p.id && m.userId == userId && m.removed,
    ),
    createdAt: p.createdAt,
  );

  PodMessage _message(_MessageRow m) => PodMessage(
    id: m.id,
    body: m.deleted ? null : m.body,
    authorDisplayName: m.deleted ? null : names[m.authorId],
    isMine: m.authorId == userId,
    isDeleted: m.deleted,
    createdAt: m.createdAt,
  );

  Future<T> _read<T>(T Function() f) async {
    if (readFailure case final failure?) throw failure;
    return f();
  }

  @override
  Future<List<Pod>> fetchMyPods() => _read(
    () => [
      for (final p in _pods.reversed)
        if (_role(p.id) != null) _view(p),
    ],
  );

  @override
  Future<List<Pod>> discoverPods({
    String? query,
    PodCursor? before,
    int limit = 20,
  }) => _read(() {
    final q = query?.trim().toLowerCase() ?? '';
    final list =
        _pods
            .where((p) => p.visibility == PodVisibility.public)
            .where((p) => q.isEmpty || p.name.toLowerCase().contains(q))
            .where(
              (p) => before == null || p.createdAt.isBefore(before.createdAt),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return [for (final p in list.take(limit)) _view(p)];
  });

  @override
  Future<Pod> fetchPod(String podId) => _read(() {
    final p = _pod(podId);
    if (p.visibility == PodVisibility.private &&
        _role(podId) == null &&
        !_invited(podId)) {
      throw const PodFailure(PodFailureType.notFound);
    }
    return _view(p);
  });

  @override
  Future<String> createPod(PodDraft draft) async {
    if (PodRules.validateDraft(draft) case final type?) throw PodFailure(type);
    final id = _id('pod');
    final description = draft.description.trim();
    _pods.add(
      _PodRow(
        id,
        draft.name.trim(),
        description.isEmpty ? null : description,
        draft.visibility,
        _tick(),
      ),
    );
    _members.add(_MemberRow(_id('m'), id, userId, PodRole.owner, _tick()));
    return id;
  }

  @override
  Future<void> updatePod(String podId, PodDraft draft) async {
    _requireManager(podId);
    final p = _pod(podId);
    final description = draft.description.trim();
    p
      ..name = draft.name.trim()
      ..description = description.isEmpty ? null : description;
  }

  @override
  Future<void> joinPod(String podId) async {
    final p = _pod(podId);
    if (_role(podId) != null) return;
    if (p.visibility != PodVisibility.public) {
      throw const PodFailure(PodFailureType.notFound);
    }
    if (_members.any((m) => m.podId == podId && m.userId == userId)) {
      throw const PodFailure(PodFailureType.removedFromPod);
    }
    _addMember(podId);
  }

  @override
  Future<void> leavePod(String podId) async {
    final row = _current(podId, userId);
    if (row == null) return;
    if (row.role == PodRole.owner) {
      throw const PodFailure(PodFailureType.ownerCannotLeave);
    }
    _members.remove(row);
  }

  @override
  Future<List<PodMember>> fetchMembers(String podId) => _read(() {
    _requireMember(podId);
    return [
      for (final m in _members.where((m) => m.podId == podId && !m.removed))
        PodMember(
          id: m.id,
          displayName: names[m.userId],
          role: m.role,
          joinedAt: m.joinedAt,
          isMe: m.userId == userId,
        ),
    ]..sort((a, b) => a.role.index.compareTo(b.role.index));
  });

  _MemberRow _target(String memberId) {
    final t = _members.where((m) => m.id == memberId && !m.removed).firstOrNull;
    if (t == null || _role(t.podId) == null) {
      throw const PodFailure(PodFailureType.memberNotFound);
    }
    return t;
  }

  @override
  Future<void> removeMember(String memberId) async {
    final t = _target(memberId);
    final me = _role(t.podId);
    final allowed =
        t.userId != userId &&
        (me == PodRole.owner && t.role != PodRole.owner ||
            me == PodRole.admin && t.role == PodRole.member);
    if (!allowed) throw const PodFailure(PodFailureType.notAllowed);
    t.removed = true;
  }

  @override
  Future<void> setMemberRole(String memberId, PodRole role) async {
    if (role == PodRole.owner) {
      throw const PodFailure(PodFailureType.invalidRole);
    }
    final t = _target(memberId);
    if (_role(t.podId) != PodRole.owner || t.role == PodRole.owner) {
      throw const PodFailure(PodFailureType.notAllowed);
    }
    t.role = role;
  }

  @override
  Future<void> invite(String podId, String email) async {
    _requireManager(podId);
    inviteCalls.add(email);
    final invitee = accounts[email.trim().toLowerCase()];
    if (invitee == null ||
        invitee == userId ||
        _current(podId, invitee) != null ||
        _invites.any(
          (i) =>
              i.podId == podId &&
              i.inviteeId == invitee &&
              i.status == 'pending',
        )) {
      return;
    }
    _invites.add(_InviteRow(_id('inv'), podId, invitee, userId, _tick()));
  }

  @override
  Future<void> revokeInvite(String podId, String email) async {
    _requireManager(podId);
    final invitee = accounts[email.trim().toLowerCase()];
    for (final i in _invites) {
      if (i.podId == podId && i.inviteeId == invitee && i.status == 'pending') {
        i.status = 'revoked';
      }
    }
  }

  @override
  Future<List<PodInvite>> fetchMyInvites() => _read(
    () => [
      for (final i in _invites.reversed)
        if (i.inviteeId == userId && i.status == 'pending')
          PodInvite(
            id: i.id,
            podId: i.podId,
            podName: _pod(i.podId).name,
            visibility: _pod(i.podId).visibility,
            memberCount: _count(i.podId),
            invitedByDisplayName: names[i.invitedBy],
            createdAt: i.at,
          ),
    ],
  );

  @override
  Future<void> respondToInvite(String inviteId, {required bool accept}) async {
    final i = _invites
        .where(
          (i) =>
              i.id == inviteId &&
              i.inviteeId == userId &&
              i.status == 'pending',
        )
        .firstOrNull;
    if (i == null) throw const PodFailure(PodFailureType.inviteNotFound);
    if (accept && _role(i.podId) == null) {
      _addMember(i.podId);
    }
    i.status = accept ? 'accepted' : 'declined';
  }

  @override
  Future<List<PodMessage>> fetchMessages(
    String podId, {
    PodCursor? before,
    int limit = 50,
  }) => _read(() {
    _requireMember(podId);
    final rows =
        _messages
            .where((m) => m.podId == podId)
            .where(
              (m) => before == null || m.createdAt.isBefore(before.createdAt),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return [for (final m in rows.take(limit)) _message(m)];
  });

  @override
  Future<PodMessage?> fetchMessage(String podId, String messageId) => _read(() {
    _requireMember(podId);
    final m = _messages
        .where((m) => m.podId == podId && m.id == messageId)
        .firstOrNull;
    return m == null ? null : _message(m);
  });

  @override
  Future<PodMessage> sendMessage(String podId, String body) async {
    if (sendFailure case final failure?) throw failure;
    _requireMember(podId);
    if (PodRules.validateMessage(body) case final type?) throw PodFailure(type);
    final row = _MessageRow(_id('msg'), podId, userId, body.trim(), _tick());
    _messages.add(row);
    return _message(row);
  }

  @override
  Future<void> deleteMessage(String messageId) async {
    final m = _messages.where((m) => m.id == messageId).firstOrNull;
    final role = m == null ? null : _role(m.podId);
    if (m == null || role == null) {
      throw const PodFailure(PodFailureType.messageNotFound);
    }
    if (m.authorId != userId && !role.canManage) {
      throw const PodFailure(PodFailureType.notAllowed);
    }
    m
      ..deleted = true
      ..body = null;
  }

  @override
  Stream<PodSignal> signals(String podId) =>
      (_signals[podId] ??= StreamController<PodSignal>.broadcast()).stream;
}
