import 'pod.dart';
import 'pod_draft.dart';
import 'pod_failure.dart';

/// Limits shared with the database (see the pods migration).
abstract final class PodRules {
  static const minNameLength = 3;
  static const maxNameLength = 60;
  static const maxDescriptionLength = 500;
  static const maxMessageLength = 2000;
  static const maxEmailLength = 320;
  static const maxMembers = 500;

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static PodFailureType? validateDraft(PodDraft draft) {
    final name = draft.name.trim().length;
    if (name < minNameLength || name > maxNameLength) {
      return PodFailureType.invalidName;
    }
    if (draft.description.trim().length > maxDescriptionLength) {
      return PodFailureType.descriptionTooLong;
    }
    return null;
  }

  static PodFailureType? validateMessage(String body) {
    final length = body.trim().length;
    return length == 0 || length > maxMessageLength
        ? PodFailureType.invalidMessage
        : null;
  }

  static PodFailureType? validateEmail(String email) {
    final value = email.trim();
    return value.length > maxEmailLength || !_email.hasMatch(value)
        ? PodFailureType.invalidEmail
        : null;
  }

  /// Owners remove admins and members; admins remove members.
  static bool canRemove(PodRole? me, PodMember target) =>
      !target.isMe &&
      switch (me) {
        PodRole.owner => target.role != PodRole.owner,
        PodRole.admin => target.role == PodRole.member,
        _ => false,
      };

  /// Only the owner promotes members or demotes admins.
  static bool canChangeRole(PodRole? me, PodMember target) =>
      me == PodRole.owner && target.role != PodRole.owner;

  /// Authors delete their own messages; owners and admins delete any.
  static bool canDeleteMessage(PodRole? me, PodMessage message) =>
      !message.isDeleted &&
      !message.isPending &&
      (message.isMine || (me?.canManage ?? false));
}
