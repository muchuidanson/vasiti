import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/posts_providers.dart';
import '../domain/post.dart';
import '../domain/post_draft.dart';
import '../domain/post_failure.dart';
import '../domain/post_rules.dart';
import 'create_post_controller.dart';
import 'post_failure_message.dart';

class CreatePostScreen extends ConsumerStatefulWidget {
  const CreatePostScreen({super.key});

  @override
  ConsumerState<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends ConsumerState<CreatePostScreen> {
  final _bodyController = TextEditingController();
  final _attachments = <MediaAttachment>[];
  bool _isAnonymous = false;

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  int get _remaining => PostRules.maxAttachments - _attachments.length;

  CreatePostController get _controller =>
      ref.read(createPostControllerProvider.notifier);

  Future<void> _pick(Future<List<MediaAttachment>> Function() pick) async {
    _controller.clearError();
    try {
      final picked = await pick();
      if (!mounted || picked.isEmpty) return;
      for (final attachment in picked) {
        final error = validateAttachment(attachment);
        if (error != null) return _controller.showError(error);
      }
      setState(() => _attachments.addAll(picked.take(_remaining)));
    } on PostFailure catch (failure) {
      _controller.showError(postFailureMessage(failure));
    } catch (_) {
      _controller.showError("Couldn't open your photos. Please try again.");
    }
  }

  Future<void> _pickImages() =>
      _pick(() => ref.read(mediaPickerProvider).pickImages(max: _remaining));

  Future<void> _pickVideo() => _pick(() async {
    final video = await ref.read(mediaPickerProvider).pickVideo();
    return [?video];
  });

  Future<void> _submit() async {
    final created = await _controller.submit(
      PostDraft(
        body: _bodyController.text,
        isAnonymous: _isAnonymous,
        attachments: List.unmodifiable(_attachments),
      ),
    );
    if (created && mounted) context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(createPostControllerProvider);
    final theme = Theme.of(context);
    final busy = state.isSubmitting;
    final canAdd = !busy && _remaining > 0;

    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('New post'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                onPressed: busy ? null : _submit,
                child: const Text('Post'),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (busy) ...[
                    LinearProgressIndicator(
                      value: state.total == 0
                          ? null
                          : state.uploaded / state.total,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.isUploading
                          ? 'Uploading ${state.uploaded + 1} of ${state.total}…'
                          : 'Publishing…',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    controller: _bodyController,
                    enabled: !busy,
                    minLines: 4,
                    maxLines: 12,
                    maxLength: PostRules.maxBodyLength,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: "What's happening on campus?",
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => _controller.clearError(),
                  ),
                  const SizedBox(height: 8),
                  if (_attachments.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (i, a) in _attachments.indexed)
                          _AttachmentPreview(
                            attachment: a,
                            onRemove: busy
                                ? null
                                : () =>
                                      setState(() => _attachments.removeAt(i)),
                          ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: canAdd ? _pickImages : null,
                        icon: const Icon(Icons.photo_outlined),
                        label: const Text('Photo'),
                      ),
                      OutlinedButton.icon(
                        onPressed: canAdd ? _pickVideo : null,
                        icon: const Icon(Icons.videocam_outlined),
                        label: const Text('Video'),
                      ),
                    ],
                  ),
                  Text(
                    'Up to ${PostRules.maxAttachments} files. '
                    'Images up to 10 MB, videos up to 50 MB.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isAnonymous,
                    onChanged: busy
                        ? null
                        : (v) => setState(() => _isAnonymous = v),
                    title: const Text('Post anonymously'),
                    subtitle: const Text(
                      "Your name won't be shown to other students. "
                      'This cannot be changed after posting.',
                    ),
                  ),
                  if (state.error case final error?)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          error,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AttachmentPreview extends StatelessWidget {
  const _AttachmentPreview({required this.attachment, this.onRemove});

  final MediaAttachment attachment;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: 96,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: attachment.type == MediaType.image
                ? Image.memory(
                    attachment.bytes,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        ColoredBox(color: scheme.surfaceContainerHighest),
                  )
                : ColoredBox(
                    color: scheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.videocam,
                      color: scheme.onSurfaceVariant,
                      semanticLabel: 'Video ${attachment.name}',
                    ),
                  ),
          ),
          Align(
            alignment: Alignment.topRight,
            child: IconButton.filledTonal(
              visualDensity: VisualDensity.compact,
              iconSize: 16,
              tooltip: 'Remove',
              onPressed: onRemove,
              icon: const Icon(Icons.close),
            ),
          ),
        ],
      ),
    );
  }
}
