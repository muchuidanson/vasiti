import '../domain/pod.dart';
import '../domain/pod_draft.dart';
import '../domain/pod_failure.dart';
import '../domain/pods_repository.dart';

/// Used when Supabase is not configured: every call fails clearly.
class UnconfiguredPodsRepository implements PodsRepository {
  const UnconfiguredPodsRepository();

  static const _failure = PodFailure(PodFailureType.notConfigured);

  @override
  Future<List<Pod>> fetchMyPods() => Future.error(_failure);

  @override
  Future<List<Pod>> discoverPods({
    String? query,
    PodCursor? before,
    int limit = 20,
  }) => Future.error(_failure);

  @override
  Future<Pod> fetchPod(String podId) => Future.error(_failure);

  @override
  Future<String> createPod(PodDraft draft) => Future.error(_failure);

  @override
  Future<void> updatePod(String podId, PodDraft draft) =>
      Future.error(_failure);

  @override
  Future<void> joinPod(String podId) => Future.error(_failure);

  @override
  Future<void> leavePod(String podId) => Future.error(_failure);

  @override
  Future<List<PodMember>> fetchMembers(String podId) => Future.error(_failure);

  @override
  Future<void> removeMember(String memberId) => Future.error(_failure);

  @override
  Future<void> setMemberRole(String memberId, PodRole role) =>
      Future.error(_failure);

  @override
  Future<void> invite(String podId, String email) => Future.error(_failure);

  @override
  Future<void> revokeInvite(String podId, String email) =>
      Future.error(_failure);

  @override
  Future<List<PodInvite>> fetchMyInvites() => Future.error(_failure);

  @override
  Future<void> respondToInvite(String inviteId, {required bool accept}) =>
      Future.error(_failure);

  @override
  Future<List<PodMessage>> fetchMessages(
    String podId, {
    PodCursor? before,
    int limit = 50,
  }) => Future.error(_failure);

  @override
  Future<PodMessage?> fetchMessage(String podId, String messageId) =>
      Future.error(_failure);

  @override
  Future<PodMessage> sendMessage(String podId, String body) =>
      Future.error(_failure);

  @override
  Future<void> deleteMessage(String messageId) => Future.error(_failure);

  @override
  Stream<PodSignal> signals(String podId) => const Stream.empty();
}
