import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/post.dart';
import '../domain/post_draft.dart';
import '../domain/post_failure.dart';
import '../domain/post_rules.dart';
import '../domain/posts_repository.dart';
import 'supabase_engagement_repository.dart';

const postMediaBucket = 'post-media';

class SupabasePostsRepository implements PostsRepository {
  SupabasePostsRepository(this._client);

  final SupabaseClient _client;

  static const signedUrlLifetime = Duration(hours: 1);
  static const defaultPageSize = 20;

  @override
  Future<List<Post>> fetchFeed({
    FeedCursor? before,
    int limit = defaultPageSize,
  }) => _guard(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'get_feed',
      params: {
        'p_before_created_at': before?.createdAt.toUtc().toIso8601String(),
        'p_before_id': before?.id,
        'p_limit': limit,
      },
    );
    final posts = [
      for (final row in rows) postFromFeedRow(row as Map<String, dynamic>),
    ];
    return _withSignedUrls(posts);
  });

  Future<List<Post>> _withSignedUrls(List<Post> posts) async {
    final paths = [
      for (final post in posts)
        for (final media in post.media) media.path,
    ];
    if (paths.isEmpty) return posts;

    final urls = <String, String>{};
    try {
      final results = await _client.storage
          .from(postMediaBucket)
          .createSignedUrlsResult(paths, signedUrlLifetime.inSeconds);
      for (final result in results.whereType<SignedUrlSuccess>()) {
        urls[result.path] = result.signedUrl;
      }
    } on StorageException {
      // Posts still render; their media shows as unavailable.
    }
    return [
      for (final post in posts)
        post.copyWith(
          media: [for (final m in post.media) m.withUrl(urls[m.path])],
        ),
    ];
  }

  @override
  Future<void> createPost(PostDraft draft, {UploadProgress? onProgress}) =>
      _guard(() async {
        final storage = _client.storage.from(postMediaBucket);
        final folder = randomId();
        final uploaded = <String>[];
        final total = draft.attachments.length;
        onProgress?.call(0, total);

        try {
          for (final (i, attachment) in draft.attachments.indexed) {
            final path = '$folder/$i.${extensionForMime(attachment.mimeType)}';
            await storage.uploadBinary(
              path,
              attachment.bytes,
              fileOptions: FileOptions(contentType: attachment.mimeType),
            );
            uploaded.add(path);
            onProgress?.call(uploaded.length, total);
          }

          await _client.rpc<dynamic>(
            'create_post',
            params: {
              'p_body': draft.body.trim(),
              'p_is_anonymous': draft.isAnonymous,
              'p_media': [
                for (final path in uploaded) {'path': path},
              ],
            },
          );
        } catch (_) {
          if (uploaded.isNotEmpty) {
            await storage.remove(uploaded).catchError((_) => <FileObject>[]);
          }
          rethrow;
        }
      });

  static Future<T> _guard<T>(Future<T> Function() action) =>
      guardPostCall(action);
}

/// Converts Supabase and network errors into [PostFailure]s.
Future<T> guardPostCall<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on PostFailure {
    rethrow;
  } on PostgrestException catch (e) {
    throw mapPostgrestException(e);
  } on StorageException catch (e) {
    throw PostFailure(
      PostFailureType.uploadFailed,
      debugMessage: '${e.statusCode}: ${e.message}',
    );
  } on AuthException catch (e) {
    throw PostFailure(
      PostFailureType.notAuthenticated,
      debugMessage: e.message,
    );
  } catch (e) {
    throw PostFailure(
      _looksLikeNetworkError(e)
          ? PostFailureType.network
          : PostFailureType.unknown,
      debugMessage: '$e',
    );
  }
}

bool _looksLikeNetworkError(Object e) {
  final text = e.toString();
  return text.contains('SocketException') ||
      text.contains('ClientException') ||
      text.contains('Failed host lookup') ||
      text.contains('XMLHttpRequest');
}

/// Maps the stable messages raised by the posts and engagement functions.
PostFailure mapPostgrestException(PostgrestException e) {
  final type = switch (e.message) {
    'post_empty' => PostFailureType.empty,
    'post_too_long' => PostFailureType.tooLong,
    'too_many_media' => PostFailureType.tooManyMedia,
    'media_too_large' => PostFailureType.mediaTooLarge,
    'invalid_media' ||
    'media_not_found' ||
    'media_already_used' => PostFailureType.invalidMedia,
    'comment_empty' => PostFailureType.commentEmpty,
    'comment_too_long' => PostFailureType.commentTooLong,
    'post_not_found' => PostFailureType.postNotFound,
    'comment_not_found' => PostFailureType.commentNotFound,
    'invalid_parent' || 'reply_to_reply' => PostFailureType.invalidReply,
    'not_comment_author' => PostFailureType.notCommentAuthor,
    'not_authenticated' => PostFailureType.notAuthenticated,
    _ when e.code == '42501' => PostFailureType.notAuthenticated,
    _ => PostFailureType.unknown,
  };
  return PostFailure(type, debugMessage: '${e.code}: ${e.message}');
}

Post postFromFeedRow(Map<String, dynamic> row) {
  final isAnonymous = row['is_anonymous'] as bool;
  return Post(
    id: row['id'] as String,
    body: row['body'] as String?,
    isAnonymous: isAnonymous,
    createdAt: DateTime.parse(row['created_at'] as String),
    authorDisplayName: isAnonymous
        ? null
        : row['author_display_name'] as String?,
    isMine: row['is_mine'] as bool? ?? false,
    media: [
      for (final m in (row['media'] as List<dynamic>? ?? const []))
        PostMedia(
          path: (m as Map<String, dynamic>)['path'] as String,
          type: m['type'] == 'video' ? MediaType.video : MediaType.image,
          mimeType: m['mime'] as String,
        ),
    ],
    votes: voteTallyFromRow(row),
    commentCount: row['comment_count'] as int? ?? 0,
  );
}

/// 128-bit random hex id for storage paths (not derived from the user).
String randomId([Random? random]) {
  final r = random ?? Random.secure();
  return List.generate(
    16,
    (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}
