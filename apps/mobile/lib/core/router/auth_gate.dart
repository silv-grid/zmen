import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/auth_repository.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import '../../features/home/presentation/home_page.dart';

/// Root of the widget tree below `MaterialApp`. Listens to Firebase's
/// auth-state stream and routes to log in, email verification, or Home.
///
/// There is no bottom tab bar: the FlutterFlow design navigates from Home
/// outward (avatar to Account Settings, "View More" to History, "Start a Test"
/// into the phase flow), so this app does the same.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = AuthRepository();

    return StreamBuilder<User?>(
      stream: repo.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
        if (user == null) return const LoginPage();
        if (!user.emailVerified) return const VerifyEmailScreen();
        return const HomePage();
      },
    );
  }
}
