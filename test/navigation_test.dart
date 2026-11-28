import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vasiti/app/app.dart';
import 'package:vasiti/app/router.dart';
import 'package:vasiti/features/auth/data/auth_repository_provider.dart';
import 'package:vasiti/features/auth/domain/auth_status.dart';
import 'package:vasiti/features/around_you/presentation/around_you_screen.dart';
import 'package:vasiti/features/home/presentation/home_screen.dart';
import 'package:vasiti/features/pods/presentation/pods_screen.dart';
import 'package:vasiti/features/posts/data/posts_providers.dart';
import 'package:vasiti/features/profile/presentation/me_screen.dart';

import 'support/fake_auth_repository.dart';
import 'support/fake_posts_repository.dart';

const _phone = Size(400, 800);
const _tablet = Size(1024, 768);

Future<GoRouter> _pumpApp(WidgetTester tester, {Size size = _phone}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = createRouter(
    authStatus: ValueNotifier(AuthStatus.authenticated),
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        routerProvider.overrideWithValue(router),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(initialUser: testUser),
        ),
        postsRepositoryProvider.overrideWithValue(
          FakePostsRepository([for (var i = 0; i < 5; i++) fakePost(i)]),
        ),
      ],
      child: const VasitiApp(),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Finder _navBarItem(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

int _selectedIndex(WidgetTester tester) =>
    tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.path;

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(_navBarItem(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('starts on Home with Home selected', (tester) async {
    final router = await _pumpApp(tester);

    expect(_location(router), AppRoutes.homePath);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Post number 0'), findsOneWidget);
    expect(_selectedIndex(tester), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('root path redirects to Home', (tester) async {
    final router = await _pumpApp(tester);

    router.go('/');
    await tester.pumpAndSettle();

    expect(_location(router), AppRoutes.homePath);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('navigates to all four destinations via the bottom bar', (
    tester,
  ) async {
    final router = await _pumpApp(tester);

    final cases = <(String, String, Type, int)>[
      ('Around You', AppRoutes.aroundYouPath, AroundYouScreen, 1),
      ('Pods', AppRoutes.podsPath, PodsScreen, 2),
      ('Me', AppRoutes.mePath, MeScreen, 3),
      ('Home', AppRoutes.homePath, HomeScreen, 0),
    ];

    for (final (label, path, screen, index) in cases) {
      await _tapTab(tester, label);

      expect(_location(router), path, reason: label);
      expect(find.byType(screen), findsOneWidget, reason: label);
      expect(_selectedIndex(tester), index, reason: label);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text(label)),
        findsOneWidget,
        reason: label,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('every destination is reachable by route name', (tester) async {
    final router = await _pumpApp(tester);

    final cases = <(String, Type, int)>[
      (AppRoutes.aroundYou, AroundYouScreen, 1),
      (AppRoutes.pods, PodsScreen, 2),
      (AppRoutes.me, MeScreen, 3),
      (AppRoutes.home, HomeScreen, 0),
    ];

    for (final (name, screen, index) in cases) {
      router.goNamed(name);
      await tester.pumpAndSettle();

      expect(find.byType(screen), findsOneWidget, reason: name);
      expect(_selectedIndex(tester), index, reason: name);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('preserves tab state when switching destinations', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = createRouter(
      authStatus: ValueNotifier(AuthStatus.authenticated),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          routerProvider.overrideWithValue(router),
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(initialUser: testUser),
          ),
          postsRepositoryProvider.overrideWithValue(
            FakePostsRepository([for (var i = 0; i < 5; i++) fakePost(i)]),
          ),
        ],
        child: const VasitiApp(),
      ),
    );
    await tester.pumpAndSettle();

    ScrollableState homeScrollable() => tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byType(Scrollable),
      ),
    );

    await tester.drag(
      find.byType(HomeScreen),
      const Offset(0, -100),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    final scrolled = homeScrollable().position.pixels;
    expect(scrolled, greaterThan(0));

    await _tapTab(tester, 'Pods');
    expect(find.byType(PodsScreen), findsOneWidget);

    await _tapTab(tester, 'Home');
    expect(homeScrollable().position.pixels, scrolled);
  });

  testWidgets('system back from a non-Home tab returns to Home', (
    tester,
  ) async {
    final router = await _pumpApp(tester);

    await _tapTab(tester, 'Pods');
    expect(_selectedIndex(tester), 2);

    final handled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(handled, isTrue);
    expect(_location(router), AppRoutes.homePath);
    expect(_selectedIndex(tester), 0);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('system back on Home exits the app', (tester) async {
    await _pumpApp(tester);

    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(calls.map((c) => c.method), contains('SystemNavigator.pop'));
  });

  testWidgets('uses a navigation rail on wide screens', (tester) async {
    await _pumpApp(tester, size: _tablet);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Me'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MeScreen), findsOneWidget);
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      3,
    );
  });
}
