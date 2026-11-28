import 'post.dart';
import 'post_comment.dart';

/// Votes, comments and replies on posts. Every call acts as the signed-in user.
abstract interface class EngagementRepository {
  /// Sets the caller's vote ([Vote.up], [Vote.down] or [Vote.none]) and returns
  /// the post's totals afterwards.
  Future<VoteTally> setVote(String postId, int value);

  /// Top-level comments oldest first, each followed by its replies.
  Future<List<PostComment>> fetchComments(
    String postId, {
    CommentCursor? after,
    int limit,
  });

  /// Adds a comment, or a reply when [parentCommentId] is set.
  Future<PostComment> addComment(
    String postId,
    String body, {
    String? parentCommentId,
  });

  Future<void> deleteComment(String commentId);
}
