import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import '../../entities/movie.dart';
import '../../screens/details_screen.dart';
import '../../screens/home_screen.dart';
import '../../screens/login_screen.dart';
import '../../screens/movie_form_screen.dart';
import '../../screens/register_screen.dart';
import '../../screens/profile_screen.dart';

/// Avisa al router cada vez que el usuario inicia o cierra sesión.
class _AuthRefreshListenable extends ChangeNotifier {
  _AuthRefreshListenable(Stream<User?> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<User?> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

const _publicRoutes = {'/login', '/register'};

final appRouter = GoRouter(
  initialLocation: '/login',
  refreshListenable:
      _AuthRefreshListenable(FirebaseAuth.instance.authStateChanges()),
  redirect: (context, state) {
    final loggedIn = FirebaseAuth.instance.currentUser != null;
    final isPublic = _publicRoutes.contains(state.matchedLocation);

    if (!loggedIn && !isPublic) return '/login';
    if (loggedIn && isPublic) return '/home';
    return null;
  },
  routes: [
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: '/home',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: '/profile',
      builder: (context, state) => const ProfileScreen(),
    ),
    GoRoute(
      path: '/details',
      builder: (context, state) {
        final movie = state.extra as Movie;
        return DetailsScreen(initialMovie: movie);
      },
    ),
    GoRoute(
      path: '/add',
      builder: (context, state) => const MovieFormScreen(),
    ),
  ],
);
