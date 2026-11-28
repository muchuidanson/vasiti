import '../domain/pod_failure.dart';
import '../domain/pod_rules.dart';

String podFailureMessage(PodFailureType type) => switch (type) {
  PodFailureType.invalidName =>
    'Give your pod a name of ${PodRules.minNameLength}–'
        '${PodRules.maxNameLength} characters.',
  PodFailureType.descriptionTooLong =>
    'Descriptions can be up to ${PodRules.maxDescriptionLength} characters.',
  PodFailureType.invalidVisibility => 'Choose public or private.',
  PodFailureType.invalidMessage =>
    'Messages need 1–${PodRules.maxMessageLength} characters.',
  PodFailureType.invalidEmail => 'Enter a valid email address.',
  PodFailureType.invalidRole => 'That role is not available.',
  PodFailureType.notFound => "This pod doesn't exist or is private.",
  PodFailureType.notMember => "You're not a member of this pod.",
  PodFailureType.notAdmin => 'Only the owner and admins can do that.',
  PodFailureType.notAllowed => "You don't have permission to do that.",
  PodFailureType.ownerCannotLeave => "The owner can't leave their pod.",
  PodFailureType.removedFromPod =>
    'You were removed from this pod. An owner or admin can invite you back.',
  PodFailureType.podFull =>
    'This pod is full (${PodRules.maxMembers} members).',
  PodFailureType.memberNotFound => 'That person is no longer a member.',
  PodFailureType.inviteNotFound => 'This invite is no longer available.',
  PodFailureType.messageNotFound => 'This message no longer exists.',
  PodFailureType.network =>
    "Couldn't reach Vasiti. Check your connection and try again.",
  PodFailureType.notAuthenticated => 'Please sign in again.',
  PodFailureType.notConfigured => 'Vasiti is not connected to a server.',
  PodFailureType.unknown => 'Something went wrong. Please try again.',
};

String podErrorMessage(Object error) => error is PodFailure
    ? podFailureMessage(error.type)
    : podFailureMessage(PodFailureType.unknown);

/// Shown after every invite, whether or not the email has an account.
const podInviteSentMessage =
    "If this email belongs to a Vasiti account, they'll see your invite.";

/// Shown after every revoke, whether or not the email had an invite.
const podInviteRevokedMessage =
    'If that email had a pending invite, it has been cancelled.';
