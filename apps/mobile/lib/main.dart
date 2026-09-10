import 'package:flutter/material.dart';

import 'core/theme/theme.dart';
import 'features/pro/presentation/ph_strip_scan_screen.dart';

void main() {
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
      home: const PhStripScanScreen(),
    );
  }
}
