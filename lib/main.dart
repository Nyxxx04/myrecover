import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'background.dart';
import 'firebase_options.dart';
import 'models/app_user.dart';
import 'screens/admin_home.dart';
import 'screens/login_screen.dart';
import 'screens/user_home.dart';
import 'services/auth_service.dart';
import 'services/notifier.dart';
import 'theme.dart';
import 'widgets/theme_reveal.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadThemeMode();
  Object? setupError;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    setupError = e;
  }
  if (setupError == null) {
    try {
      await initBackgroundChecks();
      await Notifier.init();
    } catch (_) {
      // Background matching is optional; the app works without it.
    }
  }
  runApp(MyRecoverApp(setupError: setupError));
}

class MyRecoverApp extends StatelessWidget {
  const MyRecoverApp({super.key, this.setupError});
  final Object? setupError;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: themeMode,
      builder: (context, mode, _) => MaterialApp(
        title: 'MyRecover',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: mode,
        // The circular reveal (ThemeReveal) animates theme changes instead.
        themeAnimationDuration: Duration.zero,
        builder: (context, child) => ThemeReveal(child: child!),
        // iOS rubber-band overscroll everywhere.
        scrollBehavior: const MaterialScrollBehavior().copyWith(physics: const BouncingScrollPhysics()),
        home: setupError != null ? _SetupErrorScreen(error: setupError!) : const AuthGate(),
      ),
    );
  }
}

/// Shows login when signed out, otherwise the user or admin home based on
/// the role stored in `users/{uid}`.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.instance.authStateChanges(),
      builder: (context, authSnap) {
        final firebaseUser = authSnap.data;
        final Widget child;
        if (authSnap.connectionState == ConnectionState.waiting) {
          child = const _Loading(key: ValueKey('loading'));
        } else if (firebaseUser == null) {
          child = const LoginScreen(key: ValueKey('login'));
        } else {
          child = StreamBuilder<AppUser?>(
            key: ValueKey(firebaseUser.uid),
            stream: AuthService.instance.profile(firebaseUser.uid),
            builder: (context, snap) {
              // The profile doc may not exist yet right after registering.
              final user = snap.data;
              // Only UiTM student Google accounts (and admins) get in, including
              // sessions saved from before this rule existed.
              if (user != null && !user.isAdmin && !AuthService.isAllowedEmail(firebaseUser.email)) {
                AuthService.instance.logout();
                return _fade(const LoginScreen(key: ValueKey('login')));
              }
              return _fade(
                user == null
                    ? const _Loading(key: ValueKey('profile-loading'), canCancel: true)
                    : user.isAdmin
                    ? AdminHome(key: ValueKey('admin-${user.uid}'), user: user)
                    : UserHome(key: ValueKey('user-${user.uid}'), user: user),
              );
            },
          );
        }
        return _fade(child);
      },
    );
  }
}

Widget _fade(Widget child) => AnimatedSwitcher(
  duration: const Duration(milliseconds: 450),
  switchInCurve: Curves.easeOutQuart,
  switchOutCurve: Curves.easeInOutCubic,
  transitionBuilder: (child, anim) => FadeTransition(
    opacity: anim,
    child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(anim), child: child),
  ),
  child: child,
);

/// Startup screen: the brand on green, like the login screen it usually hands
/// over to. Cancel (sign out) appears only if loading the profile gets stuck.
class _Loading extends StatefulWidget {
  const _Loading({super.key, this.canCancel = false});
  final bool canCancel;

  @override
  State<_Loading> createState() => _LoadingState();
}

class _LoadingState extends State<_Loading> {
  Timer? _timer;
  bool _showCancel = false;

  @override
  void initState() {
    super.initState();
    if (widget.canCancel) {
      _timer = Timer(const Duration(seconds: 8), () {
        if (mounted) setState(() => _showCancel = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: brandGreen,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '📦 MyRecover',
              style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text('Lost & Found', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 36),
            const SizedBox.square(
              dimension: 26,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: brandGreenLight),
            ),
            AnimatedOpacity(
              opacity: _showCancel ? 1 : 0,
              duration: const Duration(milliseconds: 300),
              child: Padding(
                padding: const EdgeInsets.only(top: 20),
                child: TextButton(
                  onPressed: _showCancel ? AuthService.instance.logout : null,
                  style: TextButton.styleFrom(foregroundColor: Colors.white70),
                  child: const Text('Taking too long? Sign out'),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SetupErrorScreen extends StatelessWidget {
  const _SetupErrorScreen({required this.error});
  final Object error;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            const Text('Firebase setup needed', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('$error', textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}
