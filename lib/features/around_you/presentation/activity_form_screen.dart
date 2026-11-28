import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../data/activities_providers.dart';
import '../domain/activity.dart';
import '../domain/activity_draft.dart';
import '../domain/activity_failure.dart';
import '../domain/activity_rules.dart';
import 'activities_map_controller.dart';
import 'activity_failure_message.dart';
import 'activity_form_controller.dart';
import 'activity_format.dart';
import 'activity_map.dart';

/// Create a new activity ([activityId] null) or edit an existing one.
class ActivityFormScreen extends ConsumerWidget {
  const ActivityFormScreen({super.key, this.activityId, this.initialLocation});

  final String? activityId;

  /// Where the pin starts when creating (the map centre the user was viewing).
  final GeoPoint? initialLocation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = activityId;
    if (id == null) {
      return _ActivityForm(
        initialLocation:
            initialLocation ??
            const GeoPoint(
              AppConstants.defaultMapLatitude,
              AppConstants.defaultMapLongitude,
            ),
      );
    }
    return ref
        .watch(activityProvider(id))
        .when(
          data: (activity) => _ActivityForm(existing: activity),
          loading: () => Scaffold(
            appBar: AppBar(title: const Text('Edit activity')),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Scaffold(
            appBar: AppBar(title: const Text('Edit activity')),
            body: Center(
              child: Text(
                activityFailureMessage(
                  error is ActivityFailure
                      ? error.type
                      : ActivityFailureType.unknown,
                ),
              ),
            ),
          ),
        );
  }
}

class _ActivityForm extends ConsumerStatefulWidget {
  const _ActivityForm({this.existing, this.initialLocation});

  final Activity? existing;
  final GeoPoint? initialLocation;

  @override
  ConsumerState<_ActivityForm> createState() => _ActivityFormState();
}

class _ActivityFormState extends ConsumerState<_ActivityForm> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _placeName;
  late ActivityCategory _category;
  late GeoPoint _location;
  late DateTime _startsAt;
  DateTime? _endsAt;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    _title = TextEditingController(text: a?.title ?? '');
    _description = TextEditingController(text: a?.description ?? '');
    _placeName = TextEditingController(text: a?.placeName ?? '');
    _category = a?.category ?? ActivityCategory.social;
    _location = a?.location ?? widget.initialLocation!;
    _startsAt = a?.startsAt.toLocal() ?? _nextHour(ref.read(clockProvider)());
    _endsAt = a?.endsAt.toLocal();
  }

  static DateTime _nextHour(DateTime now) {
    final l = now.toLocal();
    return DateTime(l.year, l.month, l.day, l.hour + 1);
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _placeName.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final now = ref.read(clockProvider)();
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 7)),
      lastDate: now.add(ActivityRules.maxLeadTime + ActivityRules.maxDuration),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _submit() async {
    final draft = ActivityDraft(
      title: _title.text,
      description: _description.text,
      category: _category,
      placeName: _placeName.text,
      location: _location,
      startsAt: _startsAt,
      endsAt: _endsAt,
    );
    final controller = ref.read(activityFormProvider.notifier);
    final id = await controller.submit(
      draft,
      editingId: widget.existing?.id,
      originalStart: widget.existing?.startsAt.toLocal(),
    );
    if (id != null && mounted) context.pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(activityFormProvider);
    final busy = state.isSubmitting;
    final theme = Theme.of(context);

    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_editing ? 'Edit activity' : 'New activity'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                key: const Key('save-activity'),
                onPressed: busy ? null : _submit,
                child: busy
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_editing ? 'Save' : 'Create'),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (state.error case final error?)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  activityFailureMessage(error),
                  key: const Key('activity-form-error'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            TextField(
              key: const Key('activity-title'),
              controller: _title,
              enabled: !busy,
              maxLength: ActivityRules.maxTitleLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('activity-description'),
              controller: _description,
              enabled: !busy,
              minLines: 2,
              maxLines: 5,
              maxLength: ActivityRules.maxDescriptionLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<ActivityCategory>(
              key: const Key('activity-category'),
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final c in ActivityCategory.values)
                  DropdownMenuItem(
                    value: c,
                    child: Row(
                      children: [
                        Icon(categoryIcon(c), size: 18),
                        const SizedBox(width: 8),
                        Text(categoryLabel(c)),
                      ],
                    ),
                  ),
              ],
              onChanged: busy
                  ? null
                  : (c) => setState(() => _category = c ?? _category),
            ),
            const SizedBox(height: 16),
            Text('Location', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Tap the map to place the pin. ${formatCoordinates(_location)}',
              key: const Key('activity-location-text'),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 240,
                child: FlutterMap(
                  key: const Key('activity-location-picker'),
                  options: MapOptions(
                    initialCenter: toLatLng(_location),
                    initialZoom: 15,
                    onTap: busy
                        ? null
                        : (_, point) =>
                              setState(() => _location = toGeoPoint(point)),
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                  ),
                  children: [
                    const ActivityMapTiles(),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: toLatLng(_location),
                          width: 36,
                          height: 36,
                          child: ActivityMarkerIcon(
                            category: _category,
                            selected: true,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('activity-place-name'),
              controller: _placeName,
              enabled: !busy,
              maxLength: ActivityRules.maxPlaceNameLength,
              decoration: const InputDecoration(
                labelText: 'Place name (optional)',
                hintText: 'e.g. Main library, 2nd floor',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              key: const Key('activity-start'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.play_circle_outline),
              title: const Text('Starts'),
              subtitle: Text(formatDateTime(_startsAt)),
              enabled: !busy,
              onTap: () async {
                final picked = await _pickDateTime(_startsAt);
                if (picked != null) setState(() => _startsAt = picked);
              },
            ),
            ListTile(
              key: const Key('activity-end'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.stop_circle_outlined),
              title: const Text('Ends'),
              subtitle: Text(
                _endsAt == null
                    ? 'Optional · defaults to 3 hours after the start'
                    : formatDateTime(_endsAt!),
              ),
              enabled: !busy,
              trailing: _endsAt == null
                  ? null
                  : IconButton(
                      tooltip: 'Clear end time',
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _endsAt = null),
                    ),
              onTap: () async {
                final picked = await _pickDateTime(
                  _endsAt ?? _startsAt.add(ActivityRules.defaultDuration),
                );
                if (picked != null) setState(() => _endsAt = picked);
              },
            ),
          ],
        ),
      ),
    );
  }
}
