import 'package:flutter/material.dart';

import 'core/theme/theme.dart';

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
      home: const _ScaffoldPlaceholder(),
    );
  }
}

/// Temporary landing screen. Replaced once the router and auth gate land
/// (see `docs/ROADMAP.md`, phase 2).
class _ScaffoldPlaceholder extends StatelessWidget {
  const _ScaffoldPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ZMEN')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Screening scaffold', style: AppTypography.display),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Design tokens and URO scoring are wired. Flows are next.',
              style: AppTypography.caption,
            ),
          ],
        ),
      ),
    );
  }
}
