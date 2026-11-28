import 'package:image_picker/image_picker.dart';

import '../domain/media_picker.dart';
import '../domain/post_draft.dart';
import '../domain/post_failure.dart';
import '../domain/post_rules.dart';

class ImagePickerMediaPicker implements MediaPicker {
  ImagePickerMediaPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<List<MediaAttachment>> pickImages({required int max}) async {
    if (max <= 0) return const [];
    final files = max == 1
        ? [?await _picker.pickImage(source: ImageSource.gallery)]
        : await _picker.pickMultiImage(limit: max);
    return [for (final file in files.take(max)) await _toAttachment(file)];
  }

  @override
  Future<MediaAttachment?> pickVideo() async {
    final file = await _picker.pickVideo(source: ImageSource.gallery);
    return file == null ? null : _toAttachment(file);
  }

  static Future<MediaAttachment> _toAttachment(XFile file) async {
    final mime = resolveMimeType(file.name, file.mimeType);
    if (mime == null) {
      throw PostFailure(
        PostFailureType.invalidMedia,
        debugMessage: '${file.name}: ${file.mimeType}',
      );
    }
    return MediaAttachment(
      name: file.name,
      bytes: await file.readAsBytes(),
      mimeType: mime,
    );
  }
}
