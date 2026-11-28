import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/placeholder_view.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: const PlaceholderView(
        icon: Icons.dynamic_feed_outlined,
        title: 'Your student feed is coming soon',
        message: 'Posts, photos, videos and anonymous posts from your campus will appear here.',
      ),
    );
  }
}
