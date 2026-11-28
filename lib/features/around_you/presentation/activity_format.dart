import 'package:material_ui/material_ui.dart';

import '../domain/activity.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _two(int n) => n.toString().padLeft(2, '0');

String formatDay(DateTime t) {
  final l = t.toLocal();
  return '${_days[l.weekday - 1]} ${l.day} ${_months[l.month - 1]}';
}

String formatClock(DateTime t) {
  final l = t.toLocal();
  return '${_two(l.hour)}:${_two(l.minute)}';
}

String formatDateTime(DateTime t) => '${formatDay(t)}, ${formatClock(t)}';

/// "Sat 28 Nov, 14:00–17:00", or both full dates when it spans days.
String formatActivityTime(DateTime start, DateTime end) {
  final s = start.toLocal();
  final e = end.toLocal();
  final sameDay = s.year == e.year && s.month == e.month && s.day == e.day;
  return sameDay
      ? '${formatDateTime(s)}–${formatClock(e)}'
      : '${formatDateTime(s)} – ${formatDateTime(e)}';
}

String formatCoordinates(GeoPoint p) =>
    '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}';

String formatDistance(double meters) => meters < 1000
    ? '${meters.round()} m away'
    : '${(meters / 1000).toStringAsFixed(meters < 10000 ? 1 : 0)} km away';

String phaseLabel(ActivityPhase phase) => switch (phase) {
  ActivityPhase.upcoming => 'Upcoming',
  ActivityPhase.live => 'Live now',
  ActivityPhase.ended => 'Ended',
  ActivityPhase.cancelled => 'Cancelled',
};

String categoryLabel(ActivityCategory c) => switch (c) {
  ActivityCategory.social => 'Social',
  ActivityCategory.study => 'Study',
  ActivityCategory.sports => 'Sports',
  ActivityCategory.food => 'Food',
  ActivityCategory.music => 'Music',
  ActivityCategory.other => 'Other',
};

IconData categoryIcon(ActivityCategory c) => switch (c) {
  ActivityCategory.social => Icons.groups,
  ActivityCategory.study => Icons.menu_book,
  ActivityCategory.sports => Icons.sports_soccer,
  ActivityCategory.food => Icons.restaurant,
  ActivityCategory.music => Icons.music_note,
  ActivityCategory.other => Icons.place,
};

class PhaseChip extends StatelessWidget {
  const PhaseChip({super.key, required this.phase});

  final ActivityPhase phase;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (phase) {
      ActivityPhase.live => (scheme.primary, scheme.onPrimary),
      ActivityPhase.upcoming => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      _ => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        phaseLabel(phase),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg),
      ),
    );
  }
}
