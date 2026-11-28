import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/pods_providers.dart';
import '../domain/pod.dart';
import '../domain/pod_failure.dart';
import '../domain/pod_rules.dart';
import '../domain/pods_repository.dart';
import 'pods_controllers.dart';

class PodChatState {
  const PodChatState({
    required this.messages,
    required this.hasMore,
    this.cursor,
    this.isLoadingMore = false,
    this.loadMoreFailure,
  });

  /// Newest first. Pending (unsent) messages sit at the top.
  final List<PodMessage> messages;
  final bool hasMore;

  /// The oldest message loaded from the server; paging continues from here.
  final PodCursor? cursor;
  final bool isLoadingMore;
  final PodFailure? loadMoreFailure;

  PodChatState copyWith({
    List<PodMessage>? messages,
    bool? hasMore,
    PodCursor? cursor,
    bool isLoadingMore = false,
    PodFailure? loadMoreFailure,
  }) => PodChatState(
    messages: messages ?? this.messages,
    hasMore: hasMore ?? this.hasMore,
    cursor: cursor ?? this.cursor,
    isLoadingMore: isLoadingMore,
    loadMoreFailure: loadMoreFailure,
  );
}

/// Messages for one pod, kept live through the pod's private channel. Every
/// reload goes through the server's membership check, so a removed member gets
/// a [PodFailureType.notMember] error instead of new content.
class PodChatController extends AsyncNotifier<PodChatState> {
  PodChatController(this.podId);

  final String podId;

  static const pageSize = 50;

  int _pendingSeq = 0;
  final _deleting = <String>{};

  PodsRepository get _repo => ref.read(podsRepositoryProvider);

  @override
  Future<PodChatState> build() async {
    final sub = _repo.signals(podId).listen(_onSignal);
    ref.onDispose(sub.cancel);
    return _page(null);
  }

  Future<PodChatState> _page(PodCursor? before) async {
    final rows = await _repo.fetchMessages(
      podId,
      before: before,
      limit: pageSize,
    );
    return PodChatState(
      messages: rows,
      hasMore: rows.length == pageSize,
      cursor: rows.isEmpty
          ? before
          : PodCursor(createdAt: rows.last.createdAt, id: rows.last.id),
    );
  }

  void _lostAccess(PodFailure failure) {
    state = AsyncError(failure, StackTrace.current);
    ref
      ..invalidate(podProvider(podId))
      ..invalidate(myPodsProvider);
  }

  Future<void> _onSignal(PodSignal signal) async {
    try {
      switch (signal) {
        case PodMessageChanged(:final messageId):
          final message = await _repo.fetchMessage(podId, messageId);
          if (!ref.mounted || message == null) return;
          final current = state.value;
          if (current == null) return;
          state = AsyncData(
            current.copyWith(
              messages: _upsert(current.messages, message),
              loadMoreFailure: current.loadMoreFailure,
            ),
          );
        case PodMembersChanged():
          ref
            ..invalidate(podMembersProvider(podId))
            ..invalidate(podProvider(podId));
          final pod = await _repo.fetchPod(podId);
          if (!ref.mounted) return;
          if (!pod.isMember) {
            _lostAccess(const PodFailure(PodFailureType.notMember));
          }
        case PodResync():
          await _resync();
      }
    } on PodFailure catch (failure) {
      if (!ref.mounted) return;
      if (failure.type == PodFailureType.notMember ||
          failure.type == PodFailureType.notFound) {
        _lostAccess(const PodFailure(PodFailureType.notMember));
      }
    }
  }

  Future<void> _resync() async {
    final current = state.value;
    if (current == null) return;
    final page = await _repo.fetchMessages(podId, limit: pageSize);
    if (!ref.mounted) return;
    final latest = state.value ?? current;
    final byId = {
      for (final m in latest.messages)
        if (!m.isPending) m.id: m,
    };
    for (final m in page) {
      byId[m.id] = m;
    }
    state = AsyncData(
      latest.copyWith(
        messages: [
          ...latest.messages.where((m) => m.isPending),
          ..._sorted(byId.values),
        ],
        loadMoreFailure: latest.loadMoreFailure,
      ),
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) return;
    state = AsyncData(current.copyWith(isLoadingMore: true));
    try {
      final next = await _page(current.cursor);
      if (!ref.mounted) return;
      final latest = state.value ?? current;
      final known = {for (final m in latest.messages) m.id};
      state = AsyncData(
        latest.copyWith(
          messages: [
            ...latest.messages,
            ...next.messages.where((m) => !known.contains(m.id)),
          ],
          hasMore: next.hasMore,
          cursor: next.cursor,
        ),
      );
    } on PodFailure catch (failure) {
      if (!ref.mounted) return;
      if (failure.type == PodFailureType.notMember) return _lostAccess(failure);
      state = AsyncData(
        (state.value ?? current).copyWith(loadMoreFailure: failure),
      );
    }
  }

  /// Shows [body] at once, then replaces it with the server's copy. On failure
  /// the pending message is removed and the [PodFailure] is rethrown.
  Future<void> send(String body) async {
    if (PodRules.validateMessage(body) case final type?) throw PodFailure(type);
    final pending = PodMessage(
      id: 'pending-${_pendingSeq++}',
      body: body.trim(),
      createdAt: DateTime.now(),
      isMine: true,
      isPending: true,
    );
    _update((messages) => [pending, ...messages]);
    try {
      final sent = await _repo.sendMessage(podId, body.trim());
      if (!ref.mounted) return;
      _update(
        (messages) => _upsert([
          for (final m in messages)
            if (m.id != pending.id) m,
        ], sent),
      );
    } on PodFailure catch (failure) {
      if (!ref.mounted) rethrow;
      _update(
        (messages) => [
          for (final m in messages)
            if (m.id != pending.id) m,
        ],
      );
      if (failure.type == PodFailureType.notMember) _lostAccess(failure);
      rethrow;
    }
  }

  /// Soft-deletes [message]; it stays in place as "Message deleted".
  Future<void> delete(PodMessage message) async {
    if (message.isPending || !_deleting.add(message.id)) return;
    try {
      await _repo.deleteMessage(message.id);
      if (!ref.mounted) return;
      _update(
        (messages) => [
          for (final m in messages) m.id == message.id ? m.deleted() : m,
        ],
      );
    } finally {
      _deleting.remove(message.id);
    }
  }

  void _update(List<PodMessage> Function(List<PodMessage>) change) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        messages: change(current.messages),
        loadMoreFailure: current.loadMoreFailure,
      ),
    );
  }
}

List<PodMessage> _sorted(Iterable<PodMessage> messages) {
  final list = messages.toList()
    ..sort((a, b) {
      final byTime = b.createdAt.compareTo(a.createdAt);
      return byTime != 0 ? byTime : b.id.compareTo(a.id);
    });
  return list;
}

/// Replaces the message with the same id, or inserts it in time order.
List<PodMessage> _upsert(List<PodMessage> messages, PodMessage message) {
  if (messages.any((m) => m.id == message.id)) {
    return [for (final m in messages) m.id == message.id ? message : m];
  }
  return [
    ...messages.where((m) => m.isPending),
    ..._sorted([...messages.where((m) => !m.isPending), message]),
  ];
}

final podChatProvider = AsyncNotifierProvider.autoDispose
    .family<PodChatController, PodChatState, String>(PodChatController.new);
