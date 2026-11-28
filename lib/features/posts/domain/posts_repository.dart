import 'post.dart';
import 'post_draft.dart';

/// Reports upload progress as completed / total files.
typedef UploadProgress = void Function(int completed, int total);

/// Implementations throw `PostFailure`.
abstract interface class PostsRepository {
  /// Newest first. Pass the last post of the previous page as [before].
  Future<List<Post>> fetchFeed({FeedCursor? before, int limit});

  /// Uploads attachments, then creates the post as the signed-in user.
  Future<void> createPost(PostDraft draft, {UploadProgress? onProgress});
}
