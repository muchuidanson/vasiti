import '../domain/engagement_repository.dart';
import '../domain/post.dart';
import '../domain/post_comment.dart';
import '../domain/post_failure.dart';

class UnconfiguredEngagementRepository implements EngagementRepository {
  const UnconfiguredEngagementRepository();

  static const _failure = PostFailure(PostFailureType.notConfigured);

  @override
  Future<VoteTally> setVote(String postId, int value) => Future.error(_failure);

  @override
  Future<List<PostComment>> fetchComments(
    String postId, {
    CommentCursor? after,
    int limit = 20,
  }) => Future.error(_failure);

  @override
  Future<PostComment> addComment(
    String postId,
    String body, {
    String? parentCommentId,
  }) => Future.error(_failure);

  @override
  Future<void> deleteComment(String commentId) => Future.error(_failure);
}
