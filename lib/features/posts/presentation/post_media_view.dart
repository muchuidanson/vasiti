import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../domain/post.dart';

/// Shows a post's images and videos in a grid (one or two columns).
class PostMediaView extends StatelessWidget {
  const PostMediaView({super.key, required this.media});

  final List<PostMedia> media;

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) return const SizedBox.shrink();
    final columns = media.length == 1 ? 1 : 2;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: GridView.count(
        crossAxisCount: columns,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        childAspectRatio: columns == 1 ? 4 / 3 : 1,
        children: [
          for (final item in media)
            item.type == MediaType.video
                ? _VideoTile(media: item)
                : _ImageTile(media: item),
        ],
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Icon(
        Icons.broken_image_outlined,
        color: scheme.onSurfaceVariant,
        semanticLabel: 'Media unavailable',
      ),
    );
  }
}

class _ImageTile extends StatelessWidget {
  const _ImageTile({required this.media});

  final PostMedia media;

  @override
  Widget build(BuildContext context) {
    final url = media.url;
    if (url == null) return const _Unavailable();
    return Image.network(
      url,
      fit: BoxFit.cover,
      semanticLabel: 'Post image',
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : ColoredBox(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
      errorBuilder: (context, error, stackTrace) => const _Unavailable(),
    );
  }
}

/// Loads the video only when tapped, then toggles play/pause.
class _VideoTile extends StatefulWidget {
  const _VideoTile({required this.media});

  final PostMedia media;

  @override
  State<_VideoTile> createState() => _VideoTileState();
}

class _VideoTileState extends State<_VideoTile> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _onTap() async {
    final controller = _controller;
    if (controller != null) {
      if (!controller.value.isInitialized) return;
      controller.value.isPlaying ? controller.pause() : controller.play();
      return;
    }
    final next = VideoPlayerController.networkUrl(Uri.parse(widget.media.url!))
      ..addListener(() => mounted ? setState(() {}) : null);
    setState(() => _controller = next);
    try {
      await next.initialize();
      await next.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.media.url == null || _failed) return const _Unavailable();
    final scheme = Theme.of(context).colorScheme;
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;

    return Semantics(
      button: true,
      label: 'Play video',
      child: GestureDetector(
        onTap: _onTap,
        child: ColoredBox(
          color: scheme.inverseSurface,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (ready)
                FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: controller.value.size.width,
                    height: controller.value.size.height,
                    child: VideoPlayer(controller),
                  ),
                ),
              if (controller != null && !ready)
                Center(
                  child: CircularProgressIndicator(
                    color: scheme.onInverseSurface,
                  ),
                ),
              if (controller == null || (ready && !controller.value.isPlaying))
                Center(
                  child: Icon(
                    Icons.play_circle_fill,
                    size: 56,
                    color: scheme.onInverseSurface,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
