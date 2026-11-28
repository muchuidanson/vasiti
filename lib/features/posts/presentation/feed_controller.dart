import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/posts_providers.dart';
import '../domain/post.dart';
import '../domain/post_failure.dart';

class FeedState {
  const FeedState({
    required this.posts,
    required this.hasMore,
    this.isLoadingMore = false,
    this.loadMoreFailure,
  });

  final List<Post> posts;
  final bool hasMore;
  final bool isLoadingMore;
  final PostFailure? loadMoreFailure;

  FeedState withPosts(List<Post> posts) => FeedState(
    posts: posts,
    hasMore: hasMore,
    isLoadingMore: isLoadingMore,
    loadMoreFailure: loadMoreFailure,
  );
}

class FeedController extends AsyncNotifier<FeedState> {
  static const pageSize = 20;

  @override
  Future<FeedState> build() {
    // Reload when the signed-in user changes (is_mine depends on it).
    ref.watch(authStateProvider.select((auth) => auth.value?.id));
    return _firstPage();
  }

  Future<FeedState> _firstPage() async {
    final posts = await ref
        .read(postsRepositoryProvider)
        .fetchFeed(limit: pageSize);
    return FeedState(posts: posts, hasMore: posts.length == pageSize);
  }

  /// Reloads the newest posts. Keeps the current posts and rethrows on failure.
  Future<void> refresh() async {
    if (!state.hasValue) {
      state = const AsyncLoading();
      state = await AsyncValue.guard(_firstPage);
      return;
    }
    final next = await _firstPage();
    if (ref.mounted) state = AsyncData(next);
  }

  final _votesInFlight = <String>{};

  /// Applies the vote immediately and rolls it back if the server rejects it.
  /// Taps on a post whose previous vote is still being saved are ignored.
  /// Rethrows the [PostFailure] so the UI can explain what went wrong.
  Future<void> vote(String postId, int tapped) async {
    final post = state.value?.posts.where((p) => p.id == postId).firstOrNull;
    if (post == null || !_votesInFlight.add(postId)) return;
    final before = post.votes;
    final next = Vote.next(before.myVote, tapped);
    _updatePost(postId, (p) => p.copyWith(votes: before.withMyVote(next)));
    try {
      final tally = await ref
          .read(engagementRepositoryProvider)
          .setVote(postId, next);
      if (ref.mounted) _updatePost(postId, (p) => p.copyWith(votes: tally));
    } on PostFailure catch (failure) {
      if (ref.mounted) {
        if (failure.type == PostFailureType.postNotFound) {
          _removePost(postId);
        } else {
          _updatePost(postId, (p) => p.copyWith(votes: before));
        }
      }
      rethrow;
    } finally {
      _votesInFlight.remove(postId);
    }
  }

  /// Keeps the card's comment count in step with the comments screen.
  void adjustCommentCount(String postId, int delta) => _updatePost(
    postId,
    (p) => p.copyWith(commentCount: (p.commentCount + delta).clamp(0, 1 << 31)),
  );

  void _updatePost(String postId, Post Function(Post) update) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.withPosts([
        for (final p in current.posts) p.id == postId ? update(p) : p,
      ]),
    );
  }

  void _removePost(String postId) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.withPosts([
        for (final p in current.posts)
          if (p.id != postId) p,
      ]),
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null ||
        !current.hasMore ||
        current.isLoadingMore ||
        current.posts.isEmpty) {
      return;
    }
    state = AsyncData(
      FeedState(posts: current.posts, hasMore: true, isLoadingMore: true),
    );
    try {
      final page = await ref
          .read(postsRepositoryProvider)
          .fetchFeed(
            before: FeedCursor.after(current.posts.last),
            limit: pageSize,
          );
      if (!ref.mounted) return;
      state = AsyncData(
        FeedState(
          posts: [...current.posts, ...page],
          hasMore: page.length == pageSize,
        ),
      );
    } on PostFailure catch (failure) {
      if (!ref.mounted) return;
      state = AsyncData(
        FeedState(
          posts: current.posts,
          hasMore: true,
          loadMoreFailure: failure,
        ),
      );
    }
  }
}

final feedProvider = AsyncNotifierProvider<FeedController, FeedState>(
  FeedController.new,
);
