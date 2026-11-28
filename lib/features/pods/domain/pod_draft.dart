import 'pod.dart';

/// Form input for creating or editing a pod. Visibility is fixed once created.
class PodDraft {
  const PodDraft({
    required this.name,
    this.description = '',
    this.visibility = PodVisibility.public,
  });

  final String name;
  final String description;
  final PodVisibility visibility;
}
