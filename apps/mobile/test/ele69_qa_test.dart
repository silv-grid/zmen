import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/previous_test_tile.dart';
import 'package:zmen_mobile/data/models/risk_level.dart';

final _importLine = RegExp(r'''^\s*(import|export)\s+['"]([^'"]+)['"]''');

List<String> _imports(File f) => f
    .readAsLinesSync()
    .map((l) => _importLine.firstMatch(l)?.group(2))
    .whereType<String>()
    .toList();

bool _isForbidden(String uri) =>
    uri.startsWith('package:flutter') ||
    uri.contains('/core/') ||
    uri.startsWith('core/') ||
    uri.contains('zmen_mobile/core');

// Every file under lib/data and each feature's domain folder.
Iterable<File> _dataAndDomainFiles() {
  final dirs = <Directory>[Directory('lib/data')];
  final features = Directory('lib/features');
  for (final e in features.listSync()) {
    final d = Directory('${e.path}/domain');
    if (e is Directory && d.existsSync()) dirs.add(d);
  }
  return dirs
      .expand((d) => d.listSync(recursive: true))
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
}

void main() {
  group('ELE-69 layering', () {
    test('risk_level.dart has no imports at all', () {
      final f = File('lib/data/models/risk_level.dart');
      expect(f.existsSync(), isTrue);
      expect(_imports(f), isEmpty);
    });

    test('risk_level.dart does not mention Flutter or core in code', () {
      final src = File('lib/data/models/risk_level.dart').readAsStringSync();
      expect(src.contains('package:flutter'), isFalse);
      expect(src.contains('/core/'), isFalse);
      expect(src.contains('Color'), isFalse);
    });

    test('data/domain files that use RiskLevel do not import flutter or core',
        () {
      final users = _dataAndDomainFiles()
          .where((f) => _imports(f).any((u) => u.endsWith('risk_level.dart')))
          .toList();
      expect(
        users.map((f) => f.path),
        contains('lib/features/doctor/domain/facility_relevance.dart'),
      );
      for (final f in users) {
        // Repositories may use flutter/foundation (pre-existing, not ELE-69
        // scope); they must still never reach into core/.
        final flutterOk = f.path.startsWith('lib/data/repositories/');
        final bad = _imports(f)
            .where((u) =>
                _isForbidden(u) &&
                !(flutterOk && u.startsWith('package:flutter')))
            .toList();
        expect(bad, isEmpty, reason: '${f.path} imports $bad');
      }
    });
  });

  group('ELE-69 PreviousTestTile trend icon colour', () {
    Future<Color?> iconColor(WidgetTester t, RiskLevel risk) async {
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: PreviousTestTile(
            date: '1 Jan 2026',
            diagnosis: 'Test',
            risk: risk,
          ),
        ),
      ));
      return t.widget<Icon>(find.byIcon(Icons.show_chart)).color;
    }

    testWidgets('low is riskLow', (t) async {
      expect(await iconColor(t, RiskLevel.low), AppColors.riskLow);
    });
    testWidgets('high is riskHigh', (t) async {
      expect(await iconColor(t, RiskLevel.high), AppColors.riskHigh);
    });
    testWidgets('unknown is riskUnknown', (t) async {
      expect(await iconColor(t, RiskLevel.unknown), AppColors.riskUnknown);
    });
    testWidgets('default risk is riskUnknown', (t) async {
      await t.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: PreviousTestTile(date: 'd', diagnosis: 'x'),
        ),
      ));
      expect(
        t.widget<Icon>(find.byIcon(Icons.show_chart)).color,
        AppColors.riskUnknown,
      );
    });
  });
}
