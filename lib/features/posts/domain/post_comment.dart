/// A comment or a reply (when [parentCommentId] is set). Never carries the
/// author's id; [isMine] is computed by the server for the current user.
class PostComment {
  const PostComment({
    required this.id,
    required this.postId,
    required this.createdAt,
    required this.isMine,
    this.parentCommentId,
    this.body,
    this.authorDisplayName,
    this.isDeleted = false,
  });

  final String id;
  final String postId;
  final String? parentCommentId;

  /// Null once deleted.
  final String? body;
  final DateTime createdAt;
  final String? authorDisplayName;
  final bool isMine;

  /// A deleted top-level comment is still returned while it has replies.
  final bool isDeleted;

  bool get isReply => parentCommentId != null;
}

/// A top-level comment and its replies, oldest first.
class CommentThread {
  const CommentThread({required this.comment, this.replies = const []});

  final PostComment comment;
  final List<PostComment> replies;

  CommentThread copyWith({PostComment? comment, List<PostComment>? replies}) =>
      CommentThread(
        comment: comment ?? this.comment,
        replies: replies ?? this.replies,
      );
}

/// Position after the last top-level comment of a page.
class CommentCursor {
  const CommentCursor({required this.createdAt, required this.id});

  factory CommentCursor.after(PostComment comment) =>
      CommentCursor(createdAt: comment.createdAt, id: comment.id);

  final DateTime createdAt;
  final String id;
}

/// Groups server rows (top-level comments followed by their replies) into
/// threads, keeping the server's oldest-first order.
List<CommentThread> groupIntoThreads(List<PostComment> rows) {
  final threads = <String, CommentThread>{};
  for (final row in rows.where((c) => !c.isReply)) {
    threads[row.id] = CommentThread(comment: row);
  }
  for (final reply in rows.where((c) => c.isReply)) {
    final parent = threads[reply.parentCommentId];
    if (parent == null) continue;
    threads[parent.comment.id] = parent.copyWith(
      replies: [...parent.replies, reply],
    );
  }
  return threads.values.toList();
}
