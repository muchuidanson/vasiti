import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/posts_providers.dart';
import '../domain/post_draft.dart';
import '../domain/post_failure.dart';
import '../domain/post_rules.dart';
import 'post_failure_message.dart';

class CreatePostState {
  const CreatePostState({
    this.isSubmitting = false,
    this.uploaded = 0,
    this.total = 0,
    this.error,
  });

  final bool isSubmitting;
  final int uploaded;
  final int total;

  /// User-facing validation or server error.
  final String? error;

  bool get isUploading => isSubmitting && uploaded < total;
}

class CreatePostController extends Notifier<CreatePostState> {
  @override
  CreatePostState build() => const CreatePostState();

  void showError(String message) => state = CreatePostState(error: message);

  void clearError() {
    if (state.error != null && !state.isSubmitting) {
      state = const CreatePostState();
    }
  }

  /// Returns true when the post was created.
  Future<bool> submit(PostDraft draft) async {
    if (state.isSubmitting) return false;
    final error = validatePostDraft(draft);
    if (error != null) {
      state = CreatePostState(error: error);
      return false;
    }

    final total = draft.attachments.length;
    state = CreatePostState(isSubmitting: true, total: total);
    try {
      await ref
          .read(postsRepositoryProvider)
          .createPost(
            draft,
            onProgress: (done, all) {
              if (ref.mounted) {
                state = CreatePostState(
                  isSubmitting: true,
                  uploaded: done,
                  total: all,
                );
              }
            },
          );
      if (ref.mounted) state = const CreatePostState();
      return true;
    } on PostFailure catch (failure) {
      if (ref.mounted) {
        state = CreatePostState(error: postFailureMessage(failure));
      }
      return false;
    }
  }
}

final createPostControllerProvider =
    NotifierProvider.autoDispose<CreatePostController, CreatePostState>(
      CreatePostController.new,
    );
