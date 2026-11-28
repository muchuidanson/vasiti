import 'pod.dart';
import 'pod_draft.dart';

/// A hint from a pod's live channel. Carries ids only; reload to read data.
sealed class PodSignal {
  const PodSignal();
}

/// One message was sent or deleted.
class PodMessageChanged extends PodSignal {
  const PodMessageChanged(this.messageId);

  final String messageId;
}

/// Someone joined, left, was removed or changed role.
class PodMembersChanged extends PodSignal {
  const PodMembersChanged();
}

/// The channel (re)connected; events may have been missed, so reload.
class PodResync extends PodSignal {
  const PodResync();
}

/// Backend access for pods. Implementations throw [PodFailure].
abstract interface class PodsRepository {
  /// Pods the signed-in user belongs to, most recently active first.
  Future<List<Pod>> fetchMyPods();

  /// Public pods, newest first, optionally filtered by name.
  Future<List<Pod>> discoverPods({String? query, PodCursor? before, int limit});

  /// Throws [PodFailureType.notFound] when the pod is not visible.
  Future<Pod> fetchPod(String podId);

  /// Creates a pod owned by the signed-in user and returns its id.
  Future<String> createPod(PodDraft draft);

  /// Updates name and description (owner or admin).
  Future<void> updatePod(String podId, PodDraft draft);

  Future<void> joinPod(String podId);

  Future<void> leavePod(String podId);

  Future<List<PodMember>> fetchMembers(String podId);

  Future<void> removeMember(String memberId);

  Future<void> setMemberRole(String memberId, PodRole role);

  /// Always completes the same way whether or not [email] has an account.
  Future<void> invite(String podId, String email);

  /// Always completes the same way whether or not [email] has an account.
  Future<void> revokeInvite(String podId, String email);

  Future<List<PodInvite>> fetchMyInvites();

  Future<void> respondToInvite(String inviteId, {required bool accept});

  /// Newest first.
  Future<List<PodMessage>> fetchMessages(
    String podId, {
    PodCursor? before,
    int limit,
  });

  /// One message, or null if it does not exist.
  Future<PodMessage?> fetchMessage(String podId, String messageId);

  Future<PodMessage> sendMessage(String podId, String body);

  Future<void> deleteMessage(String messageId);

  /// Live hints for [podId]. Listening opens one private channel; cancelling
  /// closes it.
  Stream<PodSignal> signals(String podId);
}
