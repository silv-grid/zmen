import 'package:flutter/material.dart';

import 'core/router/auth_gate.dart';
import 'core/theme/theme.dart';
import 'core/widgets/phone_frame.dart';
import 'data/services/firebase_status.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Never blocks launch: an unconfigured or unreachable Firebase leaves the
  // app running in a clearly-labelled offline state instead of crashing.
  await FirebaseStatus.ensureInitialised();
  runApp(const ZmenApp());
}

class ZmenApp extends StatelessWidget {
  const ZmenApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ZMEN',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // Wraps every route, including pushed pages and dialogs.
      builder: (context, child) =>
          PhoneFrame(child: child ?? const SizedBox.shrink()),
      home: const AuthGate(),
    );
  }
}
