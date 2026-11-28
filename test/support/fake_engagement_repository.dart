import 'dart:async';

import 'package:vasiti/features/posts/domain/comment_rules.dart';
import 'package:vasiti/features/posts/domain/engagement_repository.dart';
import 'package:vasiti/features/posts/domain/post.dart';
import 'package:vasiti/features/posts/domain/post_comment.dart';
import 'package:vasiti/features/posts/domain/post_failure.dart';

class _StoredComment {
  _StoredComment({
    required this.id,
    required this.postId,
    required this.authorId,
    required this.body,
    required this.createdAt,
    this.parentId,
  });

  final String id;
  final String postId;
  final String authorId;
  final String? parentId;
  String? body;
  final DateTime createdAt;
  bool deleted = false;
}

/// In-memory stand-in for the M05 database functions, including their rules
/// (one vote per user, one reply level, same-post replies, author-only delete).
class FakeEngagementRepository implements EngagementRepository {
  FakeEngagementRepository({this.userId = 'user-1', this.postIds});

  /// The signed-in user. Change it to act as someone else.
  String userId;

  /// Posts that exist; null means any id is accepted.
  final Set<String>? postIds;

  final names = <String, String>{'user-1': 'Me', 'user-2': 'Bob'};
  final votes = <String, Map<String, int>>{};
  final _comments = <_StoredComment>[];
  final voteCalls = <(String, int)>[];
  var addCalls = 0;
  var _seq = 0;

  PostFailure? voteFailure;
  PostFailure? fetchFailure;
  PostFailure? addFailure;
  Completer<void>? voteGate;
  Completer<void>? addGate;
  Completer<void>? fetchGate;

  void _requirePost(String postId) {
    if (postIds != null && !postIds!.contains(postId)) {
      throw const PostFailure(PostFailureType.postNotFound);
    }
  }

  VoteTally tally(String postId) {
    final v = votes[postId] ?? const {};
    return VoteTally(
      upvotes: v.values.where((x) => x == Vote.up).length,
      downvotes: v.values.where((x) => x == Vote.down).length,
      myVote: v[userId] ?? Vote.none,
    );
  }

  @override
  Future<VoteTally> setVote(String postId, int value) async {
    voteCalls.add((postId, value));
    await voteGate?.future;
    if (voteFailure case final failure?) throw failure;
    _requirePost(postId);
    final v = votes.putIfAbsent(postId, () => {});
    value == Vote.none ? v.remove(userId) : v[userId] = value;
    return tally(postId);
  }

  /// Adds a comment directly, as [authorId].
  String seedComment(
    String postId,
    String body, {
    String authorId = 'user-2',
    String? parentId,
  }) {
    final c = _StoredComment(
      id: 'c${++_seq}',
      postId: postId,
      authorId: authorId,
      body: body,
      parentId: parentId,
      createdAt: DateTime.utc(2026, 11, 28).add(Duration(minutes: _seq)),
    );
    _comments.add(c);
    return c.id;
  }

  int commentCount(String postId) =>
      _comments.where((c) => c.postId == postId && !c.deleted).length;

  PostComment _toComment(_StoredComment c) => PostComment(
    id: c.id,
    postId: c.postId,
    parentCommentId: c.parentId,
    body: c.deleted ? null : c.body,
    createdAt: c.createdAt,
    authorDisplayName: c.deleted ? null : names[c.authorId],
    isMine: !c.deleted && c.authorId == userId,
    isDeleted: c.deleted,
  );

  @override
  Future<List<PostComment>> fetchComments(
    String postId, {
    CommentCursor? after,
    int limit = 20,
  }) async {
    await fetchGate?.future;
    if (fetchFailure case final failure?) throw failure;
    bool hasLiveReplies(_StoredComment c) =>
        _comments.any((r) => r.parentId == c.id && !r.deleted);
    final top = _comments
        .where(
          (c) =>
              c.postId == postId &&
              c.parentId == null &&
              (!c.deleted || hasLiveReplies(c)),
        )
        .toList();
    final start = after == null
        ? 0
        : top.indexWhere((c) => c.id == after.id) + 1;
    final page = top.skip(start).take(limit).toList();
    return [
      for (final c in page) _toComment(c),
      for (final c in page)
        for (final r in _comments.where((r) => r.parentId == c.id))
          if (!r.deleted) _toComment(r),
    ];
  }

  @override
  Future<PostComment> addComment(
    String postId,
    String body, {
    String? parentCommentId,
  }) async {
    addCalls++;
    await addGate?.future;
    if (addFailure case final failure?) throw failure;
    if (CommentRules.validate(body) case final type?) throw PostFailure(type);
    _requirePost(postId);
    if (parentCommentId != null) {
      final parent = _comments
          .where((c) => c.id == parentCommentId && !c.deleted)
          .firstOrNull;
      if (parent == null) {
        throw const PostFailure(PostFailureType.commentNotFound);
      }
      if (parent.postId != postId || parent.parentId != null) {
        throw const PostFailure(PostFailureType.invalidReply);
      }
    }
    final id = seedComment(
      postId,
      body.trim(),
      authorId: userId,
      parentId: parentCommentId,
    );
    return _toComment(_comments.firstWhere((c) => c.id == id));
  }

  @override
  Future<void> deleteComment(String commentId) async {
    final c = _comments.where((c) => c.id == commentId && !c.deleted);
    if (c.isEmpty) throw const PostFailure(PostFailureType.commentNotFound);
    if (c.first.authorId != userId) {
      throw const PostFailure(PostFailureType.notCommentAuthor);
    }
    c.first
      ..deleted = true
      ..body = null;
  }
}
