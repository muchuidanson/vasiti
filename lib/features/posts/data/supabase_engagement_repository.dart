import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/engagement_repository.dart';
import '../domain/post.dart';
import '../domain/post_comment.dart';
import '../domain/post_failure.dart';
import 'supabase_posts_repository.dart';

class SupabaseEngagementRepository implements EngagementRepository {
  SupabaseEngagementRepository(this._client);

  final SupabaseClient _client;

  static const defaultPageSize = 20;

  @override
  Future<VoteTally> setVote(String postId, int value) =>
      guardPostCall(() async {
        final rows = await _client.rpc<List<dynamic>>(
          'set_post_vote',
          params: {'p_post_id': postId, 'p_value': value},
        );
        if (rows.isEmpty) throw const PostFailure(PostFailureType.unknown);
        return voteTallyFromRow(rows.first as Map<String, dynamic>);
      });

  @override
  Future<List<PostComment>> fetchComments(
    String postId, {
    CommentCursor? after,
    int limit = defaultPageSize,
  }) => guardPostCall(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'get_post_comments',
      params: {
        'p_post_id': postId,
        'p_after_created_at': after?.createdAt.toUtc().toIso8601String(),
        'p_after_id': after?.id,
        'p_limit': limit,
      },
    );
    return [
      for (final row in rows) commentFromRow(row as Map<String, dynamic>),
    ];
  });

  @override
  Future<PostComment> addComment(
    String postId,
    String body, {
    String? parentCommentId,
  }) => guardPostCall(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'add_post_comment',
      params: {
        'p_post_id': postId,
        'p_body': body.trim(),
        'p_parent_comment_id': parentCommentId,
      },
    );
    if (rows.isEmpty) throw const PostFailure(PostFailureType.unknown);
    return commentFromRow(rows.first as Map<String, dynamic>);
  });

  @override
  Future<void> deleteComment(String commentId) => guardPostCall(
    () => _client.rpc<dynamic>(
      'delete_post_comment',
      params: {'p_comment_id': commentId},
    ),
  );
}

VoteTally voteTallyFromRow(Map<String, dynamic> row) => VoteTally(
  upvotes: row['upvotes'] as int? ?? 0,
  downvotes: row['downvotes'] as int? ?? 0,
  myVote: row['my_vote'] as int? ?? Vote.none,
);

PostComment commentFromRow(Map<String, dynamic> row) {
  final isDeleted = row['is_deleted'] as bool? ?? false;
  return PostComment(
    id: row['id'] as String,
    postId: row['post_id'] as String,
    parentCommentId: row['parent_comment_id'] as String?,
    body: isDeleted ? null : row['body'] as String?,
    createdAt: DateTime.parse(row['created_at'] as String),
    authorDisplayName: isDeleted ? null : row['author_display_name'] as String?,
    isMine: !isDeleted && (row['is_mine'] as bool? ?? false),
    isDeleted: isDeleted,
  );
}
