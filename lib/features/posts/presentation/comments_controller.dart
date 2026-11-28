import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/posts_providers.dart';
import '../domain/comment_rules.dart';
import '../domain/post_comment.dart';
import '../domain/post_failure.dart';
import 'feed_controller.dart';

class CommentsState {
  const CommentsState({
    required this.threads,
    required this.hasMore,
    this.cursor,
    this.isLoadingMore = false,
    this.loadMoreFailure,
  });

  final List<CommentThread> threads;
  final bool hasMore;

  /// After the last top-level comment loaded from the server. Comments added
  /// locally don't move it, so paging never skips older comments.
  final CommentCursor? cursor;
  final bool isLoadingMore;
  final PostFailure? loadMoreFailure;

  CommentsState copyWith({
    List<CommentThread>? threads,
    bool? hasMore,
    CommentCursor? cursor,
    bool isLoadingMore = false,
    PostFailure? loadMoreFailure,
  }) => CommentsState(
    threads: threads ?? this.threads,
    hasMore: hasMore ?? this.hasMore,
    cursor: cursor ?? this.cursor,
    isLoadingMore: isLoadingMore,
    loadMoreFailure: loadMoreFailure,
  );
}

class CommentsController extends AsyncNotifier<CommentsState> {
  CommentsController(this.postId);

  final String postId;

  static const pageSize = 20;

  bool _submitting = false;
  final _deleting = <String>{};

  @override
  Future<CommentsState> build() => _page(null);

  Future<CommentsState> _page(CommentCursor? after) async {
    final rows = await ref
        .read(engagementRepositoryProvider)
        .fetchComments(postId, after: after, limit: pageSize);
    final topLevel = rows.where((c) => !c.isReply).toList();
    return CommentsState(
      threads: groupIntoThreads(rows),
      hasMore: topLevel.length == pageSize,
      cursor: topLevel.isEmpty ? after : CommentCursor.after(topLevel.last),
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) return;
    state = AsyncData(current.copyWith(isLoadingMore: true));
    try {
      final next = await _page(current.cursor);
      if (!ref.mounted) return;
      final latest = state.value ?? current;
      final known = {for (final t in latest.threads) t.comment.id};
      state = AsyncData(
        latest.copyWith(
          threads: [
            ...latest.threads,
            ...next.threads.where((t) => !known.contains(t.comment.id)),
          ],
          hasMore: next.hasMore,
          cursor: next.cursor,
        ),
      );
    } on PostFailure catch (failure) {
      if (!ref.mounted) return;
      state = AsyncData(
        (state.value ?? current).copyWith(loadMoreFailure: failure),
      );
    }
  }

  /// Adds a comment, or a reply to [parent]. Returns false without sending if
  /// another comment is still being sent. Throws [PostFailure] on errors.
  Future<bool> add(String body, {PostComment? parent}) async {
    if (_submitting) return false;
    if (CommentRules.validate(body) case final type?) throw PostFailure(type);
    _submitting = true;
    try {
      final comment = await ref
          .read(engagementRepositoryProvider)
          .addComment(postId, body.trim(), parentCommentId: parent?.id);
      if (!ref.mounted) return true;
      final current = state.value;
      if (current != null) {
        state = AsyncData(
          current.copyWith(
            threads: parent == null
                ? [...current.threads, CommentThread(comment: comment)]
                : [
                    for (final t in current.threads)
                      t.comment.id == parent.id
                          ? t.copyWith(replies: [...t.replies, comment])
                          : t,
                  ],
            loadMoreFailure: current.loadMoreFailure,
          ),
        );
      }
      _adjustFeedCount(1);
      return true;
    } finally {
      _submitting = false;
    }
  }

  /// Deletes the caller's own [comment]. A deleted top-level comment with
  /// replies stays as a "deleted" placeholder so the replies keep context.
  Future<void> delete(PostComment comment) async {
    if (!_deleting.add(comment.id)) return;
    try {
      await ref.read(engagementRepositoryProvider).deleteComment(comment.id);
      if (!ref.mounted) return;
      _removeLocally(comment);
      _adjustFeedCount(-1);
    } on PostFailure catch (failure) {
      // Already gone on the server: reflect that here too.
      if (ref.mounted && failure.type == PostFailureType.commentNotFound) {
        _removeLocally(comment);
      }
      rethrow;
    } finally {
      _deleting.remove(comment.id);
    }
  }

  void _removeLocally(PostComment comment) {
    final current = state.value;
    if (current == null) return;
    final threads = <CommentThread>[];
    for (final t in current.threads) {
      if (t.comment.id == comment.id) {
        if (t.replies.isNotEmpty) {
          threads.add(t.copyWith(comment: _deletedCopy(t.comment)));
        }
        continue;
      }
      final replies = [
        for (final r in t.replies)
          if (r.id != comment.id) r,
      ];
      if (replies.isEmpty && t.comment.isDeleted) continue;
      threads.add(t.copyWith(replies: replies));
    }
    state = AsyncData(
      current.copyWith(
        threads: threads,
        loadMoreFailure: current.loadMoreFailure,
      ),
    );
  }

  void _adjustFeedCount(int delta) {
    ref.read(feedProvider.notifier).adjustCommentCount(postId, delta);
  }
}

PostComment _deletedCopy(PostComment c) => PostComment(
  id: c.id,
  postId: c.postId,
  createdAt: c.createdAt,
  isMine: false,
  isDeleted: true,
);

final commentsProvider = AsyncNotifierProvider.autoDispose
    .family<CommentsController, CommentsState, String>(CommentsController.new);
