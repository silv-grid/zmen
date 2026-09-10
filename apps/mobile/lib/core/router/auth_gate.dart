import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/auth_repository.dart';
import '../../features/auth/presentation/sign_in_screen.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import 'main_shell.dart';

/// Root of the widget tree below `MaterialApp`. Listens to Firebase's
/// auth-state stream and routes to sign-in, email verification, or the main
/// tab shell accordingly (docs/USER_FLOWS.md, Flow 1).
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
        if (user == null) return const SignInScreen();
        if (!user.emailVerified) return const VerifyEmailScreen();
        return const MainShell();
      },
    );
  }
}
