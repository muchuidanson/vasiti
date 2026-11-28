import 'post_failure.dart';

abstract final class CommentRules {
  static const maxBodyLength = 1000;

  /// Returns the failure for [body], or null if it can be sent.
  static PostFailureType? validate(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return PostFailureType.commentEmpty;
    if (trimmed.length > maxBodyLength) return PostFailureType.commentTooLong;
    return null;
  }
}
