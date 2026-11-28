import 'post_draft.dart';

/// Lets the user choose photos or a video. Implementations throw `PostFailure`.
abstract interface class MediaPicker {
  /// Returns up to [max] images; empty if the user cancels.
  Future<List<MediaAttachment>> pickImages({required int max});

  /// Returns null if the user cancels.
  Future<MediaAttachment?> pickVideo();
}
