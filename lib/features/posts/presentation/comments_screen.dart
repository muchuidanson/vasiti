import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/comment_rules.dart';
import '../domain/post_comment.dart';
import '../domain/post_failure.dart';
import 'comments_controller.dart';
import 'post_card.dart';
import 'post_failure_message.dart';

const deletedCommentLabel = 'Comment deleted';

/// Name shown for a comment. Comments are always posted under the author's
/// profile name; nothing links them to the author of an anonymous post.
String commentAuthorLabel(PostComment comment) {
  final name = comment.authorDisplayName?.trim();
  final label = name == null || name.isEmpty ? unnamedAuthorLabel : name;
  return comment.isMine ? '$label (you)' : label;
}

class CommentsScreen extends ConsumerStatefulWidget {
  const CommentsScreen({super.key, required this.postId});

  final String postId;

  static const maxWidth = 640.0;

  @override
  ConsumerState<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends ConsumerState<CommentsScreen> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  PostComment? _replyingTo;
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _showError(PostFailure failure) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(postFailureMessage(failure))));
  }

  void _startReply(PostComment comment) {
    setState(() => _replyingTo = comment);
    _focus.requestFocus();
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final sent = await ref
          .read(commentsProvider(widget.postId).notifier)
          .add(_text.text, parent: _replyingTo);
      if (sent && mounted) {
        _text.clear();
        setState(() => _replyingTo = null);
      }
    } on PostFailure catch (failure) {
      if (mounted) _showError(failure);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(PostComment comment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(comment.isReply ? 'Delete reply?' : 'Delete comment?'),
        content: const Text("This can't be undone."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (_replyingTo?.id == comment.id) setState(() => _replyingTo = null);
    try {
      await ref.read(commentsProvider(widget.postId).notifier).delete(comment);
    } on PostFailure catch (failure) {
      if (mounted) _showError(failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final comments = ref.watch(commentsProvider(widget.postId));

    final Widget body = switch (comments) {
      AsyncData(:final value) =>
        value.threads.isEmpty
            ? const _Message(
                icon: Icons.forum_outlined,
                text: 'No comments yet. Start the conversation.',
              )
            : _CommentList(
                state: value,
                onReply: _startReply,
                onDelete: _delete,
                onLoadMore: () => ref
                    .read(commentsProvider(widget.postId).notifier)
                    .loadMore(),
              ),
      AsyncError(:final error) => _Message(
        icon: Icons.cloud_off,
        text: error is PostFailure
            ? postFailureMessage(error)
            : 'Something went wrong. Please try again.',
        onRetry: () => ref.invalidate(commentsProvider(widget.postId)),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Comments')),
      body: Column(
        children: [
          Expanded(child: body),
          if (comments.hasValue) _composer(context),
        ],
      ),
    );
  }

  Widget _composer(BuildContext context) {
    final replyingTo = _replyingTo;
    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: CommentsScreen.maxWidth),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (replyingTo != null)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Replying to ${commentAuthorLabel(replyingTo)}',
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cancel reply',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() => _replyingTo = null),
                      ),
                    ],
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('comment-field'),
                        controller: _text,
                        focusNode: _focus,
                        enabled: !_sending,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: CommentRules.maxBodyLength,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: replyingTo == null
                              ? 'Add a comment'
                              : 'Write a reply',
                          counterText: '',
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('send-comment'),
                      tooltip: 'Send',
                      onPressed: _sending ? null : _send,
                      icon: _sending
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CommentList extends StatelessWidget {
  const _CommentList({
    required this.state,
    required this.onReply,
    required this.onDelete,
    required this.onLoadMore,
  });

  final CommentsState state;
  final ValueChanged<PostComment> onReply;
  final ValueChanged<PostComment> onDelete;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final threads = state.threads;
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: threads.length + 1,
      itemBuilder: (context, index) {
        final Widget child;
        if (index < threads.length) {
          final thread = threads[index];
          child = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CommentTile(
                comment: thread.comment,
                onReply: thread.comment.isDeleted
                    ? null
                    : () => onReply(thread.comment),
                onDelete: () => onDelete(thread.comment),
              ),
              for (final reply in thread.replies)
                Padding(
                  padding: const EdgeInsets.only(left: 40),
                  child: _CommentTile(
                    comment: reply,
                    onDelete: () => onDelete(reply),
                  ),
                ),
            ],
          );
        } else {
          child = _footer(context);
        }
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: CommentsScreen.maxWidth,
            ),
            child: child,
          ),
        );
      },
    );
  }

  Widget _footer(BuildContext context) {
    final failure = state.loadMoreFailure;
    if (failure != null) {
      return Column(
        children: [
          Text(postFailureMessage(failure), textAlign: TextAlign.center),
          TextButton(onPressed: onLoadMore, child: const Text('Retry')),
        ],
      );
    }
    if (state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.hasMore) {
      return TextButton(
        onPressed: onLoadMore,
        child: const Text('Load more comments'),
      );
    }
    return const SizedBox(height: 16);
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment, this.onReply, this.onDelete});

  final PostComment comment;
  final VoidCallback? onReply;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  comment.isDeleted
                      ? deletedCommentLabel
                      : commentAuthorLabel(comment),
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: comment.isDeleted ? muted : null,
                    fontStyle: comment.isDeleted ? FontStyle.italic : null,
                  ),
                ),
              ),
              Text(
                relativeTime(comment.createdAt),
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
              if (comment.isMine && !comment.isDeleted)
                IconButton(
                  key: Key('delete-comment-${comment.id}'),
                  tooltip: comment.isReply ? 'Delete reply' : 'Delete comment',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: onDelete,
                ),
            ],
          ),
          if (comment.body case final body?) ...[
            const SizedBox(height: 2),
            Text(body, style: theme.textTheme.bodyMedium),
          ],
          if (onReply != null)
            TextButton(
              key: Key('reply-${comment.id}'),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(48, 32),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: onReply,
              child: const Text('Reply'),
            ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ],
        ),
      ),
    );
  }
}
