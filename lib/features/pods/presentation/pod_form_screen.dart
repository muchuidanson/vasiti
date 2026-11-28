import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../domain/pod.dart';
import '../domain/pod_draft.dart';
import '../domain/pod_failure.dart';
import '../domain/pod_rules.dart';
import 'pod_failure_message.dart';
import 'pod_status_view.dart';
import 'pods_controllers.dart';

/// Creates a pod, or edits name and description when [podId] is set.
class PodFormScreen extends ConsumerStatefulWidget {
  const PodFormScreen({super.key, this.podId});

  final String? podId;

  @override
  ConsumerState<PodFormScreen> createState() => _PodFormScreenState();
}

class _PodFormScreenState extends ConsumerState<PodFormScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  var _visibility = PodVisibility.public;
  var _saving = false;
  var _loaded = false;
  PodFailureType? _error;

  bool get _editing => widget.podId != null;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final draft = PodDraft(
      name: _name.text,
      description: _description.text,
      visibility: _visibility,
    );
    final invalid = PodRules.validateDraft(draft);
    setState(() => _error = invalid);
    if (invalid != null) return;
    setState(() => _saving = true);
    try {
      final actions = ref.read(podActionsProvider);
      if (_editing) {
        await actions.update(widget.podId!, draft);
        if (mounted) context.pop();
      } else {
        final id = await actions.create(draft);
        if (mounted) {
          context.pushReplacementNamed(
            AppRoutes.podChat,
            pathParameters: {'podId': id},
          );
        }
      }
    } on PodFailure catch (failure) {
      if (mounted) setState(() => _error = failure.type);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = Text(_editing ? 'Edit pod' : 'New pod');
    if (_editing && !_loaded) {
      final pod = ref.watch(podProvider(widget.podId!));
      switch (pod) {
        case AsyncData(:final value):
          _name.text = value.name;
          _description.text = value.description ?? '';
          _visibility = value.visibility;
          _loaded = true;
        case AsyncError(:final error):
          return Scaffold(
            appBar: AppBar(title: title),
            body: PodStatusView(
              icon: Icons.cloud_off,
              text: podErrorMessage(error),
              onAction: () => ref.invalidate(podProvider(widget.podId!)),
            ),
          );
        default:
          return Scaffold(
            appBar: AppBar(title: title),
            body: const Center(child: CircularProgressIndicator()),
          );
      }
    }

    final error = _error;
    return Scaffold(
      appBar: AppBar(title: title),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                key: const Key('pod-name'),
                controller: _name,
                enabled: !_saving,
                maxLength: PodRules.maxNameLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('pod-description'),
                controller: _description,
                enabled: !_saving,
                minLines: 2,
                maxLines: 5,
                maxLength: PodRules.maxDescriptionLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
              ),
              const SizedBox(height: 8),
              if (_editing)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    _visibility == PodVisibility.private
                        ? Icons.lock_outline
                        : Icons.public,
                  ),
                  title: Text(
                    _visibility == PodVisibility.private
                        ? 'Private pod'
                        : 'Public pod',
                  ),
                  subtitle: const Text('Visibility is fixed once created.'),
                )
              else
                SegmentedButton<PodVisibility>(
                  key: const Key('pod-visibility'),
                  segments: const [
                    ButtonSegment(
                      value: PodVisibility.public,
                      icon: Icon(Icons.public),
                      label: Text('Public'),
                    ),
                    ButtonSegment(
                      value: PodVisibility.private,
                      icon: Icon(Icons.lock_outline),
                      label: Text('Private'),
                    ),
                  ],
                  selected: {_visibility},
                  onSelectionChanged: _saving
                      ? null
                      : (s) => setState(() => _visibility = s.first),
                ),
              if (!_editing)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _visibility == PodVisibility.private
                        ? 'Only people you invite can find and join.'
                        : 'Anyone on Vasiti can find and join.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    podFailureMessage(error),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('save-pod'),
                onPressed: _saving ? null : _save,
                child: Text(_editing ? 'Save' : 'Create pod'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
