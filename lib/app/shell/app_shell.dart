import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/adaptive_navigation_scaffold.dart';

/// Primary destinations, in the same order as the router's shell branches.
const appDestinations = <NavigationItem>[
  NavigationItem(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
  ),
  NavigationItem(
    label: 'Around You',
    icon: Icons.explore_outlined,
    selectedIcon: Icons.explore,
  ),
  NavigationItem(
    label: 'Pods',
    icon: Icons.groups_outlined,
    selectedIcon: Icons.groups,
  ),
  NavigationItem(
    label: 'Me',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
  ),
];

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _homeBranchIndex = 0;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isHome = navigationShell.currentIndex == _homeBranchIndex;

    // System back from a non-Home tab returns to Home; from Home it exits.
    return PopScope(
      canPop: isHome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) navigationShell.goBranch(_homeBranchIndex);
      },
      child: AdaptiveNavigationScaffold(
        destinations: appDestinations,
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _onDestinationSelected,
        body: navigationShell,
      ),
    );
  }
}
