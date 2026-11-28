import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/placeholder_view.dart';

class AroundYouScreen extends StatelessWidget {
  const AroundYouScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Around You')),
      body: const PlaceholderView(
        icon: Icons.map_outlined,
        title: 'Campus discovery is coming soon',
        message: 'A mini-map with live status pins and nearby activity will appear here.',
      ),
    );
  }
}
