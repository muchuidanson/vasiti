enum MediaType { image, video }

class PostMedia {
  const PostMedia({
    required this.path,
    required this.type,
    required this.mimeType,
    this.url,
  });

  /// Object name in the `post-media` bucket.
  final String path;
  final MediaType type;
  final String mimeType;

  /// Short-lived signed URL; null if it could not be created.
  final String? url;

  PostMedia withUrl(String? url) =>
      PostMedia(path: path, type: type, mimeType: mimeType, url: url);
}

/// A post as returned by the feed. The author's id is never exposed.
class Post {
  const Post({
    required this.id,
    required this.createdAt,
    required this.isAnonymous,
    required this.isMine,
    this.body,
    this.authorDisplayName,
    this.media = const [],
  });

  final String id;
  final String? body;
  final bool isAnonymous;
  final DateTime createdAt;

  /// Always null for anonymous posts.
  final String? authorDisplayName;
  final bool isMine;
  final List<PostMedia> media;
}

/// Keyset cursor: the last post of the previous page.
class FeedCursor {
  const FeedCursor({required this.createdAt, required this.id});

  factory FeedCursor.after(Post post) =>
      FeedCursor(createdAt: post.createdAt, id: post.id);

  final DateTime createdAt;
  final String id;
}
