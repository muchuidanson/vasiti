import 'vote.dart';

export 'vote.dart';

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
    this.votes = VoteTally.none,
    this.commentCount = 0,
  });

  final String id;
  final String? body;
  final bool isAnonymous;
  final DateTime createdAt;

  /// Always null for anonymous posts.
  final String? authorDisplayName;
  final bool isMine;
  final List<PostMedia> media;
  final VoteTally votes;
  final int commentCount;

  Post copyWith({
    List<PostMedia>? media,
    VoteTally? votes,
    int? commentCount,
  }) => Post(
    id: id,
    body: body,
    isAnonymous: isAnonymous,
    createdAt: createdAt,
    authorDisplayName: authorDisplayName,
    isMine: isMine,
    media: media ?? this.media,
    votes: votes ?? this.votes,
    commentCount: commentCount ?? this.commentCount,
  );
}

/// Keyset cursor: the last post of the previous page.
class FeedCursor {
  const FeedCursor({required this.createdAt, required this.id});

  factory FeedCursor.after(Post post) =>
      FeedCursor(createdAt: post.createdAt, id: post.id);

  final DateTime createdAt;
  final String id;
}
