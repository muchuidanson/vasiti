import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/around_you/presentation/around_you_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/pods/presentation/pods_screen.dart';
import '../features/profile/presentation/me_screen.dart';
import 'shell/app_shell.dart';

abstract final class AppRoutes {
  static const homePath = '/home';
  static const aroundYouPath = '/around-you';
  static const podsPath = '/pods';
  static const mePath = '/me';

  static const home = 'home';
  static const aroundYou = 'aroundYou';
  static const pods = 'pods';
  static const me = 'me';
}

GoRouter createRouter({String initialLocation = AppRoutes.homePath}) {
  return GoRouter(
    initialLocation: initialLocation,
    redirect: (context, state) =>
        state.uri.path == '/' ? AppRoutes.homePath : null,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.home,
                path: AppRoutes.homePath,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.aroundYou,
                path: AppRoutes.aroundYouPath,
                builder: (context, state) => const AroundYouScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.pods,
                path: AppRoutes.podsPath,
                builder: (context, state) => const PodsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.me,
                path: AppRoutes.mePath,
                builder: (context, state) => const MeScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = createRouter();
  ref.onDispose(router.dispose);
  return router;
});
