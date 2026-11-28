import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../domain/pod.dart';
import '../domain/pod_failure.dart';
import '../domain/pod_rules.dart';
import 'pod_chat_controller.dart';
import 'pod_failure_message.dart';
import 'pod_status_view.dart';
import 'pods_controllers.dart';
import 'pods_screen.dart' show podSubtitle;

/// A pod's conversation for members; a join prompt for everyone else.
class PodChatScreen extends ConsumerWidget {
  const PodChatScreen({super.key, required this.podId});

  final String podId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pod = ref.watch(podProvider(podId));
    return switch (pod) {
      AsyncData(:final value) =>
        value.isMember ? _Chat(pod: value) : _NotMember(pod: value),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(title: const Text('Pod')),
        body: PodStatusView(
          icon: Icons.cloud_off,
          text: podErrorMessage(error),
          onAction: () => ref.invalidate(podProvider(podId)),
        ),
      ),
      _ => Scaffold(
        appBar: AppBar(title: const Text('Pod')),
        body: const Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class _NotMember extends ConsumerStatefulWidget {
  const _NotMember({required this.pod});

  final Pod pod;

  @override
  ConsumerState<_NotMember> createState() => _NotMemberState();
}

class _NotMemberState extends ConsumerState<_NotMember> {
  var _joining = false;

  Future<void> _join() async {
    setState(() => _joining = true);
    try {
      await ref.read(podActionsProvider).join(widget.pod.id);
    } on PodFailure catch (failure) {
      if (mounted) showPodSnackBar(context, podFailureMessage(failure.type));
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pod = widget.pod;
    final theme = Theme.of(context);
    final String note;
    if (pod.isRemoved && !pod.hasPendingInvite) {
      note = podFailureMessage(PodFailureType.removedFromPod);
    } else if (pod.hasPendingInvite) {
      note = "You're invited. Accept the invite from the Pods tab to join.";
    } else {
      note = 'Join to read and send messages.';
    }
    final canJoin =
        pod.visibility == PodVisibility.public &&
        !pod.isRemoved &&
        !pod.hasPendingInvite;
    return Scaffold(
      appBar: AppBar(title: Text(pod.name)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(pod.name, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(podSubtitle(pod.visibility, pod.memberCount)),
                if (pod.description case final d?) ...[
                  const SizedBox(height: 12),
                  Text(d, textAlign: TextAlign.center),
                ],
                const SizedBox(height: 24),
                Text(note, textAlign: TextAlign.center),
                if (canJoin) ...[
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const Key('join-pod'),
                    onPressed: _joining ? null : _join,
                    child: const Text('Join pod'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Chat extends ConsumerStatefulWidget {
  const _Chat({required this.pod});

  final Pod pod;

  static const maxWidth = 720.0;

  @override
  ConsumerState<_Chat> createState() => _ChatState();
}

class _ChatState extends ConsumerState<_Chat> {
  final _text = TextEditingController();

  String get _podId => widget.pod.id;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text;
    if (PodRules.validateMessage(body) != null) return;
    _text.clear();
    try {
      await ref.read(podChatProvider(_podId).notifier).send(body);
    } on PodFailure catch (failure) {
      if (!mounted) return;
      if (_text.text.isEmpty) _text.text = body;
      showPodSnackBar(context, podFailureMessage(failure.type));
    }
  }

  Future<void> _delete(PodMessage message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete message?'),
        content: const Text('It will show as "Message deleted" for everyone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm-delete-message'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(podChatProvider(_podId).notifier).delete(message);
    } on PodFailure catch (failure) {
      if (mounted) showPodSnackBar(context, podFailureMessage(failure.type));
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(podChatProvider(_podId));
    final pod = widget.pod;

    final Widget body = switch (chat) {
      AsyncData(:final value) when value.messages.isEmpty =>
        const PodStatusView(
          icon: Icons.chat_bubble_outline,
          text: 'No messages yet. Say hello.',
        ),
      AsyncData(:final value) => ListView.builder(
        reverse: true,
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: value.messages.length + (value.hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == value.messages.length) {
            return Padding(
              padding: const EdgeInsets.all(8),
              child: Center(
                child: TextButton(
                  key: const Key('load-older'),
                  onPressed: value.isLoadingMore
                      ? null
                      : () => ref
                            .read(podChatProvider(_podId).notifier)
                            .loadMore(),
                  child: Text(
                    value.loadMoreFailure == null
                        ? 'Load older messages'
                        : "Couldn't load. Try again",
                  ),
                ),
              ),
            );
          }
          final message = value.messages[i];
          return _MessageTile(
            message: message,
            onDelete: PodRules.canDeleteMessage(pod.myRole, message)
                ? () => _delete(message)
                : null,
          );
        },
      ),
      AsyncError(:final error) => PodStatusView(
        icon: error is PodFailure && error.type == PodFailureType.notMember
            ? Icons.block
            : Icons.cloud_off,
        text: podErrorMessage(error),
        onAction: () => ref.invalidate(podChatProvider(_podId)),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(pod.name),
        actions: [
          IconButton(
            key: const Key('pod-info'),
            tooltip: 'Pod info',
            icon: const Icon(Icons.info_outline),
            onPressed: () => context.pushNamed(
              AppRoutes.podInfo,
              pathParameters: {'podId': _podId},
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _Chat.maxWidth),
          child: Column(
            children: [
              Expanded(child: body),
              if (chat.hasValue && !chat.hasError) _composer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _composer() => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              key: const Key('message-field'),
              controller: _text,
              minLines: 1,
              maxLines: 5,
              maxLength: PodRules.maxMessageLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Message',
                counterText: '',
              ),
            ),
          ),
          IconButton(
            key: const Key('send-message'),
            tooltip: 'Send',
            onPressed: _send,
            icon: const Icon(Icons.send),
          ),
        ],
      ),
    ),
  );
}

class _MessageTile extends StatelessWidget {
  const _MessageTile({required this.message, this.onDelete});

  final PodMessage message;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final time = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(message.createdAt.toLocal()));
    final author = message.isMine
        ? 'You'
        : (message.authorDisplayName?.isNotEmpty ?? false)
        ? message.authorDisplayName!
        : 'Vasiti member';
    return ListTile(
      key: Key('message-${message.id}'),
      title: Text(
        message.isDeleted ? 'Message deleted' : author,
        style: theme.textTheme.labelMedium,
      ),
      subtitle: message.isDeleted
          ? null
          : Text(message.body ?? '', style: theme.textTheme.bodyLarge),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message.isPending ? 'Sending…' : time,
            style: theme.textTheme.bodySmall,
          ),
          if (onDelete != null)
            IconButton(
              key: Key('delete-${message.id}'),
              tooltip: 'Delete message',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}
