import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../domain/pod.dart';
import '../domain/pod_failure.dart';
import 'pod_failure_message.dart';
import 'pod_status_view.dart';
import 'pods_controllers.dart';

/// The Pods tab: pending invites, the user's pods and public discovery.
class PodsScreen extends ConsumerStatefulWidget {
  const PodsScreen({super.key});

  static const maxWidth = 720.0;

  @override
  ConsumerState<PodsScreen> createState() => _PodsScreenState();
}

class _PodsScreenState extends ConsumerState<PodsScreen> {
  final _search = TextEditingController();
  final _busy = <String>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(String podId) =>
      context.pushNamed(AppRoutes.podChat, pathParameters: {'podId': podId});

  Future<void> _run(String key, Future<void> Function() action) async {
    if (!_busy.add(key)) return;
    setState(() {});
    try {
      await action();
    } on PodFailure catch (failure) {
      if (mounted) showPodSnackBar(context, podFailureMessage(failure.type));
    } finally {
      _busy.remove(key);
      if (mounted) setState(() {});
    }
  }

  Future<void> _refresh() async {
    ref
      ..invalidate(myPodsProvider)
      ..invalidate(podInvitesProvider)
      ..invalidate(discoverPodsProvider);
    await Future.wait([
      ref.read(myPodsProvider.future).then((_) {}, onError: (_) {}),
      ref.read(podInvitesProvider.future).then((_) {}, onError: (_) {}),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final invites = ref.watch(podInvitesProvider);
    final myPods = ref.watch(myPodsProvider);
    final discover = ref.watch(discoverPodsProvider);
    final actions = ref.read(podActionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pods'),
        actions: [
          IconButton(
            key: const Key('create-pod'),
            tooltip: 'New pod',
            icon: const Icon(Icons.add),
            onPressed: () => context.pushNamed(AppRoutes.createPod),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: PodsScreen.maxWidth),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (invites.value case final list? when list.isNotEmpty) ...[
                  const _Header('Invites'),
                  for (final invite in list)
                    _InviteTile(
                      invite: invite,
                      busy: _busy.contains(invite.id),
                      onRespond: (accept) => _run(
                        invite.id,
                        () => actions.respond(invite, accept: accept),
                      ),
                    ),
                ],
                const _Header('My pods'),
                switch (myPods) {
                  AsyncData(:final value) when value.isEmpty => const _Note(
                    "You haven't joined any pods yet.",
                  ),
                  AsyncData(:final value) => Column(
                    children: [
                      for (final pod in value)
                        _PodTile(pod: pod, onTap: () => _open(pod.id)),
                    ],
                  ),
                  AsyncError(:final error) => PodStatusView(
                    icon: Icons.cloud_off,
                    text: podErrorMessage(error),
                    onAction: () => ref.invalidate(myPodsProvider),
                  ),
                  _ => const _Loading(),
                },
                const _Header('Discover'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    key: const Key('discover-search'),
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      hintText: 'Search public pods',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onSubmitted: (q) =>
                        ref.read(discoverPodsProvider.notifier).search(q),
                  ),
                ),
                switch (discover) {
                  AsyncData(:final value) when value.pods.isEmpty => _Note(
                    value.query.isEmpty
                        ? 'No public pods yet. Create the first one.'
                        : 'No public pods match "${value.query}".',
                  ),
                  AsyncData(:final value) => Column(
                    children: [
                      for (final pod in value.pods)
                        _PodTile(
                          pod: pod,
                          onTap: pod.isMember ? () => _open(pod.id) : null,
                          trailing: pod.isMember
                              ? null
                              : FilledButton.tonal(
                                  key: Key('join-${pod.id}'),
                                  onPressed: _busy.contains(pod.id)
                                      ? null
                                      : () => _run(pod.id, () async {
                                          await actions.join(pod.id);
                                          if (mounted) _open(pod.id);
                                        }),
                                  child: const Text('Join'),
                                ),
                        ),
                      if (value.loadMoreFailure case final failure?)
                        _Note(podFailureMessage(failure.type)),
                      if (value.hasMore)
                        TextButton(
                          onPressed: value.isLoadingMore
                              ? null
                              : () => ref
                                    .read(discoverPodsProvider.notifier)
                                    .loadMore(),
                          child: const Text('Load more'),
                        ),
                    ],
                  ),
                  AsyncError(:final error) => PodStatusView(
                    icon: Icons.cloud_off,
                    text: podErrorMessage(error),
                    onAction: () => ref.invalidate(discoverPodsProvider),
                  ),
                  _ => const _Loading(),
                },
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(16),
    child: Center(child: CircularProgressIndicator()),
  );
}

String podSubtitle(PodVisibility visibility, int memberCount) {
  final kind = visibility == PodVisibility.private ? 'Private' : 'Public';
  return '$kind · $memberCount ${memberCount == 1 ? 'member' : 'members'}';
}

class _PodTile extends StatelessWidget {
  const _PodTile({required this.pod, this.onTap, this.trailing});

  final Pod pod;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    key: Key('pod-${pod.id}'),
    leading: CircleAvatar(
      child: Icon(pod.isPrivate ? Icons.lock_outline : Icons.groups_outlined),
    ),
    title: Text(pod.name),
    subtitle: Text(
      [
        podSubtitle(pod.visibility, pod.memberCount),
        if (pod.myRole case final role? when role.canManage) podRoleLabel(role),
      ].join(' · '),
    ),
    trailing: trailing,
    onTap: onTap,
  );
}

class _InviteTile extends StatelessWidget {
  const _InviteTile({
    required this.invite,
    required this.busy,
    required this.onRespond,
  });

  final PodInvite invite;
  final bool busy;
  final void Function(bool accept) onRespond;

  @override
  Widget build(BuildContext context) {
    final from = invite.invitedByDisplayName;
    return ListTile(
      key: Key('invite-${invite.id}'),
      leading: const CircleAvatar(child: Icon(Icons.mail_outline)),
      title: Text(invite.podName),
      subtitle: Text(
        [
          podSubtitle(invite.visibility, invite.memberCount),
          if (from != null && from.isNotEmpty) 'Invited by $from',
        ].join(' · '),
      ),
      trailing: Wrap(
        spacing: 4,
        children: [
          TextButton(
            key: Key('decline-${invite.id}'),
            onPressed: busy ? null : () => onRespond(false),
            child: const Text('Decline'),
          ),
          FilledButton(
            key: Key('accept-${invite.id}'),
            onPressed: busy ? null : () => onRespond(true),
            child: const Text('Accept'),
          ),
        ],
      ),
    );
  }
}
