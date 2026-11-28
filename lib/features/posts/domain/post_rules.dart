import 'post.dart';
import 'post_draft.dart';

/// Limits shared with `create_post()` and the `post-media` bucket.
abstract final class PostRules {
  static const maxBodyLength = 2000;
  static const maxAttachments = 4;
  static const maxImageBytes = 10 * 1024 * 1024;
  static const maxVideoBytes = 50 * 1024 * 1024;
  static const imageMimeTypes = {
    'image/jpeg',
    'image/png',
    'image/webp',
    'image/gif',
  };
  static const videoMimeTypes = {'video/mp4', 'video/quicktime', 'video/webm'};
}

const _mimeByExtension = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'gif': 'image/gif',
  'mp4': 'video/mp4',
  'm4v': 'video/mp4',
  'mov': 'video/quicktime',
  'webm': 'video/webm',
};

/// Picks a supported MIME type from [reported] or the file extension.
String? resolveMimeType(String fileName, String? reported) {
  final mime = reported?.toLowerCase();
  if (mime != null &&
      (PostRules.imageMimeTypes.contains(mime) ||
          PostRules.videoMimeTypes.contains(mime))) {
    return mime;
  }
  final dot = fileName.lastIndexOf('.');
  if (dot < 0) return null;
  return _mimeByExtension[fileName.substring(dot + 1).toLowerCase()];
}

String extensionForMime(String mime) => switch (mime) {
  'image/jpeg' => 'jpg',
  'image/png' => 'png',
  'image/webp' => 'webp',
  'image/gif' => 'gif',
  'video/quicktime' => 'mov',
  'video/webm' => 'webm',
  _ => 'mp4',
};

String? validateAttachment(MediaAttachment a) {
  final supported = a.type == MediaType.image
      ? PostRules.imageMimeTypes
      : PostRules.videoMimeTypes;
  if (!supported.contains(a.mimeType)) {
    return '${a.name}: this file type is not supported.';
  }
  final limit = a.type == MediaType.image
      ? PostRules.maxImageBytes
      : PostRules.maxVideoBytes;
  if (a.sizeBytes > limit) {
    final label = a.type == MediaType.image ? 'Images' : 'Videos';
    return '${a.name}: $label must be ${limit ~/ (1024 * 1024)} MB or smaller.';
  }
  return null;
}

/// Returns a user-facing error, or null if [draft] can be posted.
String? validatePostDraft(PostDraft draft) {
  final body = draft.body.trim();
  if (body.isEmpty && draft.attachments.isEmpty) {
    return 'Write something or add a photo or video.';
  }
  if (body.length > PostRules.maxBodyLength) {
    return 'Posts can be up to ${PostRules.maxBodyLength} characters.';
  }
  if (draft.attachments.length > PostRules.maxAttachments) {
    return 'You can attach up to ${PostRules.maxAttachments} files.';
  }
  for (final attachment in draft.attachments) {
    final error = validateAttachment(attachment);
    if (error != null) return error;
  }
  return null;
}
