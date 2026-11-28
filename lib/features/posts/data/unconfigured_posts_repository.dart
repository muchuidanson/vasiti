import '../domain/post.dart';
import '../domain/post_draft.dart';
import '../domain/post_failure.dart';
import '../domain/posts_repository.dart';

class UnconfiguredPostsRepository implements PostsRepository {
  const UnconfiguredPostsRepository();

  static const _failure = PostFailure(PostFailureType.notConfigured);

  @override
  Future<List<Post>> fetchFeed({FeedCursor? before, int limit = 20}) =>
      Future.error(_failure);

  @override
  Future<void> createPost(PostDraft draft, {UploadProgress? onProgress}) =>
      Future.error(_failure);
}
