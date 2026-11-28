import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/pods_providers.dart';
import '../domain/pod.dart';
import '../domain/pod_draft.dart';
import '../domain/pod_failure.dart';
import '../domain/pod_rules.dart';

final myPodsProvider = FutureProvider.autoDispose<List<Pod>>(
  (ref) => ref.watch(podsRepositoryProvider).fetchMyPods(),
);

final podInvitesProvider = FutureProvider.autoDispose<List<PodInvite>>(
  (ref) => ref.watch(podsRepositoryProvider).fetchMyInvites(),
);

final podProvider = FutureProvider.autoDispose.family<Pod, String>(
  (ref, podId) => ref.watch(podsRepositoryProvider).fetchPod(podId),
);

final podMembersProvider = FutureProvider.autoDispose
    .family<List<PodMember>, String>(
      (ref, podId) => ref.watch(podsRepositoryProvider).fetchMembers(podId),
    );

class DiscoverState {
  const DiscoverState({
    required this.pods,
    required this.hasMore,
    this.query = '',
    this.isLoadingMore = false,
    this.loadMoreFailure,
  });

  final List<Pod> pods;
  final bool hasMore;
  final String query;
  final bool isLoadingMore;
  final PodFailure? loadMoreFailure;

  DiscoverState copyWith({
    List<Pod>? pods,
    bool? hasMore,
    bool isLoadingMore = false,
    PodFailure? loadMoreFailure,
  }) => DiscoverState(
    pods: pods ?? this.pods,
    hasMore: hasMore ?? this.hasMore,
    query: query,
    isLoadingMore: isLoadingMore,
    loadMoreFailure: loadMoreFailure,
  );
}

/// Public pods, searchable by name and paged.
class DiscoverPodsController extends AsyncNotifier<DiscoverState> {
  static const pageSize = 20;

  String _query = '';

  @override
  Future<DiscoverState> build() => _page(_query, null);

  Future<DiscoverState> _page(String query, PodCursor? before) async {
    final pods = await ref
        .read(podsRepositoryProvider)
        .discoverPods(
          query: query.isEmpty ? null : query,
          before: before,
          limit: pageSize,
        );
    return DiscoverState(
      pods: pods,
      hasMore: pods.length == pageSize,
      query: query,
    );
  }

  Future<void> search(String query) async {
    _query = query.trim();
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _page(_query, null));
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) return;
    if (current.pods.isEmpty) return;
    state = AsyncData(current.copyWith(isLoadingMore: true));
    final last = current.pods.last;
    try {
      final next = await _page(
        current.query,
        PodCursor(createdAt: last.createdAt, id: last.id),
      );
      if (!ref.mounted) return;
      final known = {for (final p in current.pods) p.id};
      state = AsyncData(
        current.copyWith(
          pods: [
            ...current.pods,
            ...next.pods.where((p) => !known.contains(p.id)),
          ],
          hasMore: next.hasMore,
        ),
      );
    } on PodFailure catch (failure) {
      if (!ref.mounted) return;
      state = AsyncData(current.copyWith(loadMoreFailure: failure));
    }
  }
}

final discoverPodsProvider =
    AsyncNotifierProvider.autoDispose<DiscoverPodsController, DiscoverState>(
      DiscoverPodsController.new,
    );

/// Membership, invite and moderation actions. Each validates locally where it
/// can, calls the server, then refreshes what changed. Throws [PodFailure].
class PodActions {
  PodActions(this._ref);

  final Ref _ref;

  void _refreshPod(String podId) {
    _ref
      ..invalidate(podProvider(podId))
      ..invalidate(podMembersProvider(podId))
      ..invalidate(myPodsProvider)
      ..invalidate(discoverPodsProvider);
  }

  Future<String> create(PodDraft draft) async {
    if (PodRules.validateDraft(draft) case final type?) throw PodFailure(type);
    final id = await _ref.read(podsRepositoryProvider).createPod(draft);
    _ref
      ..invalidate(myPodsProvider)
      ..invalidate(discoverPodsProvider);
    return id;
  }

  Future<void> update(String podId, PodDraft draft) async {
    if (PodRules.validateDraft(draft) case final type?) throw PodFailure(type);
    await _ref.read(podsRepositoryProvider).updatePod(podId, draft);
    _refreshPod(podId);
  }

  Future<void> join(String podId) async {
    await _ref.read(podsRepositoryProvider).joinPod(podId);
    _refreshPod(podId);
  }

  Future<void> leave(String podId) async {
    await _ref.read(podsRepositoryProvider).leavePod(podId);
    _refreshPod(podId);
  }

  Future<void> respond(PodInvite invite, {required bool accept}) async {
    try {
      await _ref
          .read(podsRepositoryProvider)
          .respondToInvite(invite.id, accept: accept);
    } finally {
      _ref.invalidate(podInvitesProvider);
    }
    _refreshPod(invite.podId);
  }

  /// Completes the same way whether or not [email] has an account.
  Future<void> invite(String podId, String email) async {
    if (PodRules.validateEmail(email) case final type?) throw PodFailure(type);
    await _ref.read(podsRepositoryProvider).invite(podId, email.trim());
  }

  Future<void> revokeInvite(String podId, String email) async {
    if (PodRules.validateEmail(email) case final type?) throw PodFailure(type);
    await _ref.read(podsRepositoryProvider).revokeInvite(podId, email.trim());
  }

  Future<void> removeMember(String podId, PodMember member) async {
    try {
      await _ref.read(podsRepositoryProvider).removeMember(member.id);
    } finally {
      _refreshPod(podId);
    }
  }

  Future<void> setRole(String podId, PodMember member, PodRole role) async {
    try {
      await _ref.read(podsRepositoryProvider).setMemberRole(member.id, role);
    } finally {
      _ref.invalidate(podMembersProvider(podId));
    }
  }
}

final podActionsProvider = Provider<PodActions>(PodActions.new);
