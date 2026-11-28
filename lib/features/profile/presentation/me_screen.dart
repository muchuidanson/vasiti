import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/placeholder_view.dart';

class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Me')),
      body: const PlaceholderView(
        icon: Icons.badge_outlined,
        title: 'Your profile is coming soon',
        message: 'Your student profile and badges will appear here.',
      ),
    );
  }
}
