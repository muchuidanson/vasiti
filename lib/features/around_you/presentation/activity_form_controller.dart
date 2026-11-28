import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/activities_providers.dart';
import '../domain/activity_draft.dart';
import '../domain/activity_failure.dart';
import '../domain/activity_rules.dart';
import 'activities_map_controller.dart';

class ActivityFormState {
  const ActivityFormState({this.isSubmitting = false, this.error});

  final bool isSubmitting;
  final ActivityFailureType? error;
}

/// Creates, edits and cancels activities. The server checks ownership; this
/// only validates input early and refreshes what is on screen.
class ActivityFormController extends Notifier<ActivityFormState> {
  @override
  ActivityFormState build() => const ActivityFormState();

  void clearError() =>
      state = ActivityFormState(isSubmitting: state.isSubmitting);

  /// Saves [draft] as a new activity, or as an edit of [editingId]. Returns
  /// the activity id, or null when validation or the server rejected it.
  Future<String?> submit(
    ActivityDraft draft, {
    String? editingId,
    DateTime? originalStart,
  }) async {
    if (state.isSubmitting) return null;
    final now = ref.read(clockProvider)();
    final invalid = ActivityRules.validate(
      draft,
      now,
      originalStart: originalStart,
    );
    if (invalid != null) {
      state = ActivityFormState(error: invalid);
      return null;
    }
    state = const ActivityFormState(isSubmitting: true);
    final repository = ref.read(activitiesRepositoryProvider);
    try {
      final id = editingId ?? await repository.createActivity(draft);
      if (editingId != null) await repository.updateActivity(editingId, draft);
      _refresh(id);
      if (ref.mounted) state = const ActivityFormState();
      return id;
    } on ActivityFailure catch (failure) {
      if (ref.mounted) state = ActivityFormState(error: failure.type);
      return null;
    }
  }

  /// Cancels the signed-in user's activity. Rethrows [ActivityFailure].
  Future<void> cancel(String id) async {
    await ref.read(activitiesRepositoryProvider).cancelActivity(id);
    _refresh(id);
  }

  void _refresh(String id) {
    ref.invalidate(activityProvider(id));
    ref.read(activitiesChangedProvider.notifier).bump();
  }
}

final activityFormProvider =
    NotifierProvider.autoDispose<ActivityFormController, ActivityFormState>(
      ActivityFormController.new,
    );
