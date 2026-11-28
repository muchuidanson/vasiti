import 'dart:typed_data';

import 'post.dart';

/// A file picked by the user, ready to upload.
class MediaAttachment {
  const MediaAttachment({
    required this.name,
    required this.bytes,
    required this.mimeType,
  });

  final String name;
  final Uint8List bytes;
  final String mimeType;

  int get sizeBytes => bytes.length;
  MediaType get type =>
      mimeType.startsWith('video/') ? MediaType.video : MediaType.image;
}

class PostDraft {
  const PostDraft({
    this.body = '',
    this.isAnonymous = false,
    this.attachments = const [],
  });

  final String body;
  final bool isAnonymous;
  final List<MediaAttachment> attachments;
}
