import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/placeholder_view.dart';

class PodsScreen extends StatelessWidget {
  const PodsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pods')),
      body: const PlaceholderView(
        icon: Icons.groups_outlined,
        title: 'Pods are coming soon',
        message:
            'Student communities and group conversations will appear here.',
      ),
    );
  }
}
