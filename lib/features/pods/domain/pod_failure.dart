enum PodFailureType {
  invalidName,
  descriptionTooLong,
  invalidVisibility,
  invalidMessage,
  invalidEmail,
  invalidRole,
  notFound,
  notMember,
  notAdmin,
  notAllowed,
  ownerCannotLeave,
  removedFromPod,
  podFull,
  memberNotFound,
  inviteNotFound,
  messageNotFound,
  network,
  notAuthenticated,
  notConfigured,
  unknown,
}

class PodFailure implements Exception {
  const PodFailure(this.type, {this.debugMessage});

  final PodFailureType type;
  final String? debugMessage;

  @override
  String toString() => 'PodFailure($type, $debugMessage)';
}
