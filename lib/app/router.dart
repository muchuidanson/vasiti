import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/domain/auth_status.dart';
import '../features/auth/presentation/auth_providers.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/auth/presentation/splash_screen.dart';
import '../features/auth/presentation/verify_otp_screen.dart';
import '../features/around_you/domain/activity.dart';
import '../features/around_you/presentation/activity_details_screen.dart';
import '../features/around_you/presentation/activity_form_screen.dart';
import '../features/around_you/presentation/around_you_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/pods/presentation/pod_chat_screen.dart';
import '../features/pods/presentation/pod_form_screen.dart';
import '../features/pods/presentation/pod_info_screen.dart';
import '../features/pods/presentation/pods_screen.dart';
import '../features/posts/presentation/comments_screen.dart';
import '../features/posts/presentation/create_post_screen.dart';
import '../features/profile/presentation/me_screen.dart';
import 'shell/app_shell.dart';

abstract final class AppRoutes {
  static const splashPath = '/splash';
  static const signInPath = '/sign-in';
  static const verifyOtpPath = '/sign-in/verify';
  static const homePath = '/home';
  static const aroundYouPath = '/around-you';
  static const podsPath = '/pods';
  static const mePath = '/me';
  static const createPostPath = '/compose';
  static const postCommentsPath = '/posts/:postId/comments';
  static const createActivityPath = '/activities/new';
  static const activityDetailsPath = '/activities/:activityId';
  static const createPodPath = '/pods/new';
  static const podChatPath = '/pods/:podId';
  static const podInfoPath = '/pods/:podId/info';
  static const editPodPath = '/pods/:podId/edit';

  static const splash = 'splash';
  static const signIn = 'signIn';
  static const verifyOtp = 'verifyOtp';
  static const home = 'home';
  static const aroundYou = 'aroundYou';
  static const pods = 'pods';
  static const me = 'me';
  static const createPost = 'createPost';
  static const postComments = 'postComments';
  static const createActivity = 'createActivity';
  static const activityDetails = 'activityDetails';
  static const editActivity = 'editActivity';
  static const createPod = 'createPod';
  static const podChat = 'podChat';
  static const podInfo = 'podInfo';
  static const editPod = 'editPod';
}

/// Decides where to send the user for [location] given [status].
/// Returns null to allow navigation.
String? authRedirect(AuthStatus status, Uri location) {
  final path = location.path;
  final onSplash = path == AppRoutes.splashPath;
  final onAuthFlow =
      path == AppRoutes.signInPath ||
      path.startsWith('${AppRoutes.signInPath}/');

  switch (status) {
    case AuthStatus.unknown:
      return onSplash ? null : AppRoutes.splashPath;
    case AuthStatus.unauthenticated:
      return onAuthFlow ? null : AppRoutes.signInPath;
    case AuthStatus.authenticated:
      return onAuthFlow || onSplash || path == '/' ? AppRoutes.homePath : null;
  }
}

/// Reads `?lat=&lng=` into a valid point, or null.
GeoPoint? _locationFrom(Uri uri) {
  final lat = double.tryParse(uri.queryParameters['lat'] ?? '');
  final lng = double.tryParse(uri.queryParameters['lng'] ?? '');
  if (lat == null || lng == null) return null;
  final point = GeoPoint(lat, lng);
  return point.isValid ? point : null;
}

GoRouter createRouter({
  required ValueListenable<AuthStatus> authStatus,
  String initialLocation = AppRoutes.homePath,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: authStatus,
    redirect: (context, state) => authRedirect(authStatus.value, state.uri),
    routes: [
      GoRoute(
        name: AppRoutes.splash,
        path: AppRoutes.splashPath,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        name: AppRoutes.createPost,
        path: AppRoutes.createPostPath,
        builder: (context, state) => const CreatePostScreen(),
      ),
      GoRoute(
        name: AppRoutes.postComments,
        path: AppRoutes.postCommentsPath,
        builder: (context, state) =>
            CommentsScreen(postId: state.pathParameters['postId']!),
      ),
      GoRoute(
        name: AppRoutes.createActivity,
        path: AppRoutes.createActivityPath,
        builder: (context, state) =>
            ActivityFormScreen(initialLocation: _locationFrom(state.uri)),
      ),
      GoRoute(
        name: AppRoutes.activityDetails,
        path: AppRoutes.activityDetailsPath,
        builder: (context, state) => ActivityDetailsScreen(
          activityId: state.pathParameters['activityId']!,
        ),
        routes: [
          GoRoute(
            name: AppRoutes.editActivity,
            path: 'edit',
            builder: (context, state) => ActivityFormScreen(
              activityId: state.pathParameters['activityId']!,
            ),
          ),
        ],
      ),
      GoRoute(
        name: AppRoutes.signIn,
        path: AppRoutes.signInPath,
        builder: (context, state) => const SignInScreen(),
        routes: [
          GoRoute(
            name: AppRoutes.verifyOtp,
            path: 'verify',
            redirect: (context, state) =>
                (state.uri.queryParameters['email'] ?? '').isEmpty
                ? AppRoutes.signInPath
                : null,
            builder: (context, state) =>
                VerifyOtpScreen(email: state.uri.queryParameters['email']!),
          ),
        ],
      ),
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
                routes: [
                  GoRoute(
                    name: AppRoutes.createPod,
                    path: 'new',
                    builder: (context, state) => const PodFormScreen(),
                  ),
                  GoRoute(
                    name: AppRoutes.podChat,
                    path: ':podId',
                    builder: (context, state) =>
                        PodChatScreen(podId: state.pathParameters['podId']!),
                    routes: [
                      GoRoute(
                        name: AppRoutes.podInfo,
                        path: 'info',
                        builder: (context, state) => PodInfoScreen(
                          podId: state.pathParameters['podId']!,
                        ),
                      ),
                      GoRoute(
                        name: AppRoutes.editPod,
                        path: 'edit',
                        builder: (context, state) => PodFormScreen(
                          podId: state.pathParameters['podId']!,
                        ),
                      ),
                    ],
                  ),
                ],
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
  final authStatus = ValueNotifier(ref.read(authStatusProvider));
  ref.listen(authStatusProvider, (_, next) => authStatus.value = next);

  final router = createRouter(authStatus: authStatus);
  ref.onDispose(() {
    router.dispose();
    authStatus.dispose();
  });
  return router;
});
