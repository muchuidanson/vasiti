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
