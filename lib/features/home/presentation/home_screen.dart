import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../shared/widgets/placeholder_view.dart';
import '../../posts/domain/post_failure.dart';
import '../../posts/presentation/feed_controller.dart';
import '../../posts/presentation/post_card.dart';
import '../../posts/presentation/post_failure_message.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const maxFeedWidth = 640.0;

  Future<void> _compose(BuildContext context, WidgetRef ref) async {
    final created = await context.pushNamed<bool>(AppRoutes.createPost);
    if (created == true && context.mounted) {
      await _refresh(context, ref);
    }
  }

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(feedProvider.notifier).refresh();
    } on PostFailure catch (failure) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(postFailureMessage(failure))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(feedProvider);

    final Widget body = switch (feed) {
      AsyncData(:final value) => RefreshIndicator(
        onRefresh: () => _refresh(context, ref),
        child: value.posts.isEmpty
            ? const PlaceholderView(
                icon: Icons.dynamic_feed_outlined,
                title: 'No posts yet',
                message: 'Be the first to share something with your campus.',
              )
            : _FeedList(state: value),
      ),
      AsyncError(:final error) => _FeedError(
        message: error is PostFailure
            ? postFailureMessage(error)
            : 'Something went wrong. Please try again.',
        onRetry: () => ref.invalidate(feedProvider),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: body,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _compose(context, ref),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('New post'),
      ),
    );
  }
}

class _FeedList extends ConsumerWidget {
  const _FeedList({required this.state});

  final FeedState state;

  Future<void> _vote(
    BuildContext context,
    WidgetRef ref,
    String postId,
    int value,
  ) async {
    try {
      await ref.read(feedProvider.notifier).vote(postId, value);
    } on PostFailure catch (failure) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(postFailureMessage(failure))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = state.posts;
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 8, bottom: 96),
      itemCount: posts.length + 1,
      itemBuilder: (context, index) {
        if (index >= posts.length - 3 && state.hasMore) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => ref.read(feedProvider.notifier).loadMore(),
          );
        }
        final Widget child = index < posts.length
            ? PostCard(
                post: posts[index],
                onVote: (value) => _vote(context, ref, posts[index].id, value),
                onOpenComments: () => context.pushNamed(
                  AppRoutes.postComments,
                  pathParameters: {'postId': posts[index].id},
                ),
              )
            : _FeedFooter(state: state);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: HomeScreen.maxFeedWidth,
            ),
            child: child,
          ),
        );
      },
    );
  }
}

class _FeedFooter extends ConsumerWidget {
  const _FeedFooter({required this.state});

  final FeedState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failure = state.loadMoreFailure;
    final Widget child;
    if (failure != null) {
      child = Column(
        children: [
          Text(postFailureMessage(failure), textAlign: TextAlign.center),
          TextButton(
            onPressed: () => ref.read(feedProvider.notifier).loadMore(),
            child: const Text('Retry'),
          ),
        ],
      );
    } else if (state.hasMore) {
      child = const CircularProgressIndicator();
    } else {
      child = Text(
        "You're all caught up",
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(child: child),
    );
  }
}

class _FeedError extends StatelessWidget {
  const _FeedError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
