import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/activities_providers.dart';
import '../domain/activity.dart';
import 'activity_format.dart';

/// Bottom-sheet summary shown when a marker or card is tapped.
class ActivityPreview extends ConsumerWidget {
  const ActivityPreview({
    super.key,
    required this.activity,
    required this.onOpenDetails,
  });

  final Activity activity;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.watch(clockProvider)();
    final a = activity;
    return SafeArea(
      child: Padding(
        key: Key('activity-preview-${a.id}'),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  categoryIcon(a.category),
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(a.title, style: theme.textTheme.titleLarge),
                ),
                PhaseChip(phase: a.phaseAt(now)),
              ],
            ),
            const SizedBox(height: 12),
            _InfoRow(
              icon: Icons.schedule,
              text: formatActivityTime(a.startsAt, a.endsAt),
            ),
            _InfoRow(
              icon: Icons.place_outlined,
              text: [
                a.placeName ?? formatCoordinates(a.location),
                if (a.distanceMeters != null) formatDistance(a.distanceMeters!),
              ].join(' · '),
            ),
            _InfoRow(
              icon: Icons.person_outline,
              text: a.isMine
                  ? 'Hosted by you'
                  : 'Hosted by ${a.hostDisplayName ?? 'a Vasiti student'}',
            ),
            if (a.description != null) ...[
              const SizedBox(height: 8),
              Text(
                a.description!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onOpenDetails,
                child: const Text('View details'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.outline),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

/// Compact card for the "nearby" strip under the map.
class ActivityCard extends ConsumerWidget {
  const ActivityCard({super.key, required this.activity, required this.onTap});

  final Activity activity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.watch(clockProvider)();
    final a = activity;
    return SizedBox(
      width: 240,
      child: Card(
        key: Key('activity-card-${a.id}'),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        a.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    PhaseChip(phase: a.phaseAt(now)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  formatDateTime(a.startsAt),
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  [
                    a.placeName ?? categoryLabel(a.category),
                    if (a.distanceMeters != null)
                      formatDistance(a.distanceMeters!),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
