import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/auth_repository.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import 'main_shell.dart';

/// Root of the widget tree below `MaterialApp`. Listens to Firebase's
/// user-changes stream and routes to log in, email verification, or Home.
///
/// `userChanges` (not `authStateChanges`) also emits after a reload, so a
/// verified email moves on to Home. The verify screen additionally tells the
/// gate when its own check succeeds, and the gate re-reads `currentUser`, so
/// leaving Verify Email never depends on that emission alone.
///
/// Signed-in users land in [MainShell], which owns the persistent navigation
/// bar. The test flow is pushed over that shell as a full-screen route.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, this.auth});

  /// Injected in tests; the app uses the default repository.
  final AuthRepository? auth;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final _repo = widget.auth ?? AuthRepository();
  late final _changes = _repo.userChanges;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _changes,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
        if (user == null) return const LoginPage();
        // The latest reload lives on currentUser, even before the stream
        // catches up.
        final verified = (_repo.currentUser ?? user).emailVerified;
        if (!verified) {
          return VerifyEmailScreen(
            auth: _repo,
            onVerified: () {
              if (mounted) setState(() {});
            },
          );
        }
        return const MainShell();
      },
    );
  }
}
