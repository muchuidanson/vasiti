import 'package:material_ui/material_ui.dart';

import '../domain/post.dart';
import 'post_media_view.dart';

const anonymousAuthorLabel = 'Anonymous';
const unnamedAuthorLabel = 'Vasiti member';

/// Name shown for [post]. Anonymous posts never show a name, even if one is
/// present in the data.
String authorLabel(Post post) {
  if (post.isAnonymous) {
    return post.isMine ? '$anonymousAuthorLabel (you)' : anonymousAuthorLabel;
  }
  final name = post.authorDisplayName?.trim();
  final label = name == null || name.isEmpty ? unnamedAuthorLabel : name;
  return post.isMine ? '$label (you)' : label;
}

String relativeTime(DateTime time, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(time);
  if (diff.inMinutes < 1) return 'now';
  if (diff.inHours < 1) return '${diff.inMinutes}m';
  if (diff.inDays < 1) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  final local = time.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

class PostCard extends StatelessWidget {
  const PostCard({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = post.body;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  child: Icon(
                    post.isAnonymous ? Icons.visibility_off : Icons.person,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    authorLabel(post),
                    style: theme.textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  relativeTime(post.createdAt),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            if (body != null) ...[
              const SizedBox(height: 12),
              Text(body, style: theme.textTheme.bodyLarge),
            ],
            if (post.media.isNotEmpty) ...[
              const SizedBox(height: 12),
              PostMediaView(media: post.media),
            ],
          ],
        ),
      ),
    );
  }
}
