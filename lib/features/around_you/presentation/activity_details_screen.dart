import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../data/activities_providers.dart';
import '../domain/activity.dart';
import '../domain/activity_failure.dart';
import 'activities_map_controller.dart';
import 'activity_failure_message.dart';
import 'activity_form_controller.dart';
import 'activity_format.dart';
import 'activity_map.dart';

class ActivityDetailsScreen extends ConsumerWidget {
  const ActivityDetailsScreen({super.key, required this.activityId});

  final String activityId;

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this activity?'),
        content: const Text(
          'It will be removed from the map for everyone. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            key: const Key('confirm-cancel-activity'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel activity'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(activityFormProvider.notifier).cancel(activityId);
      messenger.showSnackBar(
        const SnackBar(content: Text('Activity cancelled.')),
      );
    } on ActivityFailure catch (failure) {
      messenger.showSnackBar(
        SnackBar(content: Text(activityFailureMessage(failure.type))),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activity = ref.watch(activityProvider(activityId));
    // Keeps the form controller alive while a cancel is in flight.
    ref.watch(activityFormProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Activity')),
      body: activity.when(
        skipLoadingOnRefresh: false,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  error is ActivityFailure
                      ? activityFailureMessage(error.type)
                      : activityFailureMessage(ActivityFailureType.unknown),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref.invalidate(activityProvider(activityId)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (a) =>
            _Details(activity: a, onCancel: () => _cancel(context, ref)),
      ),
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.activity, required this.onCancel});

  final Activity activity;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.watch(clockProvider)();
    final a = activity;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(a.title, style: theme.textTheme.headlineSmall),
            ),
            PhaseChip(phase: a.phaseAt(now)),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          categoryLabel(a.category),
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.schedule),
          title: Text(formatActivityTime(a.startsAt, a.endsAt)),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.place_outlined),
          title: Text(a.placeName ?? 'Pinned location'),
          subtitle: Text(formatCoordinates(a.location)),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.person_outline),
          title: Text(
            a.isMine
                ? 'Hosted by you'
                : 'Hosted by ${a.hostDisplayName ?? 'a Vasiti student'}',
          ),
        ),
        if (a.description != null) ...[
          const SizedBox(height: 8),
          Text(a.description!, style: theme.textTheme.bodyLarge),
        ],
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 180,
            child: FlutterMap(
              options: MapOptions(
                initialCenter: toLatLng(a.location),
                initialZoom: 15,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.none,
                ),
              ),
              children: [
                const ActivityMapTiles(),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: toLatLng(a.location),
                      width: 36,
                      height: 36,
                      child: ActivityMarkerIcon(category: a.category),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (a.canManageAt(now)) ...[
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('edit-activity'),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                  onPressed: () => context.pushNamed(
                    AppRoutes.editActivity,
                    pathParameters: {'activityId': a.id},
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonalIcon(
                  key: const Key('cancel-activity'),
                  icon: const Icon(Icons.event_busy),
                  label: const Text('Cancel activity'),
                  onPressed: onCancel,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
