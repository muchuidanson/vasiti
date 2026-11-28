import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../domain/pod.dart';
import '../domain/pod_failure.dart';
import '../domain/pod_rules.dart';
import 'pod_failure_message.dart';
import 'pod_status_view.dart';
import 'pods_controllers.dart';
import 'pods_screen.dart' show podSubtitle;

enum _MemberAction { makeAdmin, makeMember, remove }

/// Pod details, members and roles, invites and leaving.
class PodInfoScreen extends ConsumerStatefulWidget {
  const PodInfoScreen({super.key, required this.podId});

  final String podId;

  @override
  ConsumerState<PodInfoScreen> createState() => _PodInfoScreenState();
}

class _PodInfoScreenState extends ConsumerState<PodInfoScreen> {
  final _email = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      await action();
      return true;
    } on PodFailure catch (failure) {
      if (mounted) showPodSnackBar(context, podFailureMessage(failure.type));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _invite({required bool revoke}) async {
    final email = _email.text;
    final actions = ref.read(podActionsProvider);
    final ok = await _run(
      () => revoke
          ? actions.revokeInvite(widget.podId, email)
          : actions.invite(widget.podId, email),
    );
    if (!ok || !mounted) return;
    _email.clear();
    showPodSnackBar(
      context,
      revoke ? podInviteRevokedMessage : podInviteSentMessage,
    );
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('confirm-action'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _memberAction(PodMember member, _MemberAction action) async {
    final actions = ref.read(podActionsProvider);
    final name = _name(member);
    switch (action) {
      case _MemberAction.makeAdmin:
        await _run(() => actions.setRole(widget.podId, member, PodRole.admin));
      case _MemberAction.makeMember:
        await _run(() => actions.setRole(widget.podId, member, PodRole.member));
      case _MemberAction.remove:
        if (!await _confirm(
          'Remove $name?',
          "They'll lose access to this pod's messages straight away.",
          'Remove',
        )) {
          return;
        }
        await _run(() => actions.removeMember(widget.podId, member));
    }
  }

  Future<void> _leave(Pod pod) async {
    if (!await _confirm(
      'Leave ${pod.name}?',
      pod.isPrivate
          ? "You'll need a new invite to come back."
          : 'You can join again later.',
      'Leave',
    )) {
      return;
    }
    final ok = await _run(() => ref.read(podActionsProvider).leave(pod.id));
    if (ok && mounted) context.goNamed(AppRoutes.pods);
  }

  String _name(PodMember m) => m.isMe
      ? 'You'
      : (m.displayName?.isNotEmpty ?? false)
      ? m.displayName!
      : 'Vasiti member';

  @override
  Widget build(BuildContext context) {
    final pod = ref.watch(podProvider(widget.podId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pod info'),
        actions: [
          if (pod.value case final p? when p.canManage)
            IconButton(
              key: const Key('edit-pod'),
              tooltip: 'Edit pod',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.pushNamed(
                AppRoutes.editPod,
                pathParameters: {'podId': widget.podId},
              ),
            ),
        ],
      ),
      body: switch (pod) {
        AsyncData(:final value) when !value.isMember => PodStatusView(
          icon: Icons.block,
          text: podFailureMessage(PodFailureType.notMember),
        ),
        AsyncData(:final value) => _body(context, value),
        AsyncError(:final error) => PodStatusView(
          icon: Icons.cloud_off,
          text: podErrorMessage(error),
          onAction: () => ref.invalidate(podProvider(widget.podId)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _body(BuildContext context, Pod pod) {
    final theme = Theme.of(context);
    final members = ref.watch(podMembersProvider(pod.id));
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(pod.name, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(podSubtitle(pod.visibility, pod.memberCount)),
                  if (pod.description case final d?) ...[
                    const SizedBox(height: 12),
                    Text(d),
                  ],
                ],
              ),
            ),
            if (pod.canManage) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: Text('Invite', style: theme.textTheme.titleMedium),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: TextField(
                  key: const Key('invite-email'),
                  controller: _email,
                  enabled: !_busy,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  maxLength: PodRules.maxEmailLength,
                  decoration: const InputDecoration(
                    labelText: 'Email of their Vasiti account',
                    counterText: '',
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      key: const Key('send-invite'),
                      onPressed: _busy ? null : () => _invite(revoke: false),
                      child: const Text('Send invite'),
                    ),
                    TextButton(
                      key: const Key('revoke-invite'),
                      onPressed: _busy ? null : () => _invite(revoke: true),
                      child: const Text('Cancel invite'),
                    ),
                  ],
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
              child: Text(
                'Members (${pod.memberCount}/${PodRules.maxMembers})',
                style: theme.textTheme.titleMedium,
              ),
            ),
            switch (members) {
              AsyncData(:final value) => Column(
                children: [for (final m in value) _memberTile(pod, m)],
              ),
              AsyncError(:final error) => PodStatusView(
                icon: Icons.cloud_off,
                text: podErrorMessage(error),
                onAction: () => ref.invalidate(podMembersProvider(pod.id)),
              ),
              _ => const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            },
            if (pod.myRole != PodRole.owner)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: OutlinedButton.icon(
                  key: const Key('leave-pod'),
                  onPressed: _busy ? null : () => _leave(pod),
                  icon: const Icon(Icons.logout),
                  label: const Text('Leave pod'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _memberTile(Pod pod, PodMember member) {
    final canRemove = PodRules.canRemove(pod.myRole, member);
    final canChangeRole = PodRules.canChangeRole(pod.myRole, member);
    return ListTile(
      key: Key('member-${member.id}'),
      leading: const CircleAvatar(child: Icon(Icons.person_outline)),
      title: Text(_name(member)),
      subtitle: Text(
        '${podRoleLabel(member.role)} · Joined '
        '${MaterialLocalizations.of(context).formatMediumDate(member.joinedAt.toLocal())}',
      ),
      trailing: canRemove || canChangeRole
          ? PopupMenuButton<_MemberAction>(
              key: Key('member-menu-${member.id}'),
              enabled: !_busy,
              onSelected: (a) => _memberAction(member, a),
              itemBuilder: (context) => [
                if (canChangeRole && member.role == PodRole.member)
                  const PopupMenuItem(
                    value: _MemberAction.makeAdmin,
                    child: Text('Make admin'),
                  ),
                if (canChangeRole && member.role == PodRole.admin)
                  const PopupMenuItem(
                    value: _MemberAction.makeMember,
                    child: Text('Remove admin role'),
                  ),
                if (canRemove)
                  const PopupMenuItem(
                    value: _MemberAction.remove,
                    child: Text('Remove from pod'),
                  ),
              ],
            )
          : null,
    );
  }
}
