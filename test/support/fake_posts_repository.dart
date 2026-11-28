import 'dart:async';

import 'package:vasiti/features/posts/domain/media_picker.dart';
import 'package:vasiti/features/posts/domain/post.dart';
import 'package:vasiti/features/posts/domain/post_draft.dart';
import 'package:vasiti/features/posts/domain/post_failure.dart';
import 'package:vasiti/features/posts/domain/posts_repository.dart';

Post fakePost(
  int i, {
  bool anonymous = false,
  String? name = 'Alice',
  bool mine = false,
  List<PostMedia> media = const [],
}) => Post(
  id: 'post-$i',
  body: 'Post number $i',
  isAnonymous: anonymous,
  createdAt: DateTime.utc(2026, 11, 28).subtract(Duration(minutes: i)),
  authorDisplayName: name,
  isMine: mine,
  media: media,
);

/// In-memory feed, newest first.
class FakePostsRepository implements PostsRepository {
  FakePostsRepository([List<Post>? posts]) : posts = posts ?? [];

  final List<Post> posts;
  final fetchCalls = <FeedCursor?>[];
  final created = <PostDraft>[];

  PostFailure? fetchFailure;
  PostFailure? createFailure;
  Completer<void>? createGate;
  Completer<void>? fetchGate;

  @override
  Future<List<Post>> fetchFeed({FeedCursor? before, int limit = 20}) async {
    fetchCalls.add(before);
    await fetchGate?.future;
    if (fetchFailure case final failure?) throw failure;
    final start = before == null
        ? 0
        : posts.indexWhere((p) => p.id == before.id) + 1;
    return posts.skip(start).take(limit).toList();
  }

  @override
  Future<void> createPost(PostDraft draft, {UploadProgress? onProgress}) async {
    final total = draft.attachments.length;
    onProgress?.call(0, total);
    await createGate?.future;
    if (createFailure case final failure?) throw failure;
    for (var i = 1; i <= total; i++) {
      onProgress?.call(i, total);
    }
    created.add(draft);
    posts.insert(
      0,
      Post(
        id: 'new-${created.length}',
        body: draft.body.trim().isEmpty ? null : draft.body.trim(),
        isAnonymous: draft.isAnonymous,
        createdAt: DateTime.now(),
        authorDisplayName: draft.isAnonymous ? null : 'Me',
        isMine: true,
      ),
    );
  }
}

class FakeMediaPicker implements MediaPicker {
  List<MediaAttachment> images = [];
  MediaAttachment? video;

  @override
  Future<List<MediaAttachment>> pickImages({required int max}) async =>
      images.take(max).toList();

  @override
  Future<MediaAttachment?> pickVideo() async => video;
}
