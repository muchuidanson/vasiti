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
  const PostCard({
    super.key,
    required this.post,
    this.onVote,
    this.onOpenComments,
  });

  final Post post;

  /// Called with [Vote.up] or [Vote.down] when a vote button is tapped.
  final ValueChanged<int>? onVote;
  final VoidCallback? onOpenComments;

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
            const SizedBox(height: 4),
            EngagementBar(
              post: post,
              onVote: onVote,
              onOpenComments: onOpenComments,
            ),
          ],
        ),
      ),
    );
  }
}

class EngagementBar extends StatelessWidget {
  const EngagementBar({
    super.key,
    required this.post,
    this.onVote,
    this.onOpenComments,
  });

  final Post post;
  final ValueChanged<int>? onVote;
  final VoidCallback? onOpenComments;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final votes = post.votes;
    final active = theme.colorScheme.primary;

    Widget voteButton(int value) {
      final selected = votes.myVote == value;
      final up = value == Vote.up;
      return IconButton(
        key: Key('${up ? 'upvote' : 'downvote'}-${post.id}'),
        tooltip: selected
            ? 'Remove ${up ? 'upvote' : 'downvote'}'
            : (up ? 'Upvote' : 'Downvote'),
        isSelected: selected,
        color: selected ? active : null,
        icon: Icon(up ? Icons.arrow_upward : Icons.arrow_downward),
        onPressed: onVote == null ? null : () => onVote!(value),
      );
    }

    return Row(
      children: [
        voteButton(Vote.up),
        Semantics(
          label: 'Score ${votes.score}',
          excludeSemantics: true,
          child: Text(
            '${votes.score}',
            key: Key('score-${post.id}'),
            style: theme.textTheme.labelLarge?.copyWith(
              color: votes.myVote == Vote.none ? null : active,
            ),
          ),
        ),
        voteButton(Vote.down),
        const SizedBox(width: 8),
        TextButton.icon(
          key: Key('comments-${post.id}'),
          onPressed: onOpenComments,
          icon: const Icon(Icons.mode_comment_outlined, size: 20),
          label: Text(
            '${post.commentCount}',
            semanticsLabel: post.commentCount == 1
                ? '1 comment'
                : '${post.commentCount} comments',
          ),
        ),
      ],
    );
  }
}
