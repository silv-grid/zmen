import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/repositories/fake_facility_repository.dart';
import 'package:zmen_mobile/data/services/fake_location_service.dart';
import 'package:zmen_mobile/features/doctor/presentation/find_hospital_page.dart';

import 'helpers/fake_app_services.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// A host whose only button runs [open] with the root context.
Widget _host(FakeFacilityRepository repo, void Function(BuildContext) open) =>
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => withFakeServices(
        child ?? const SizedBox.shrink(),
        repository: repo,
        location: FakeLocationService(),
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => open(context),
            child: const Text('go'),
          ),
        ),
      ),
    );

void main() {
  group('composition root (ZmenApp cannot be pumped without Firebase)', () {
    test(
      'main.dart provides AppServices above the navigator with real services',
      () {
        final src = File('lib/main.dart').readAsStringSync();
        final builder = RegExp(r'builder:[^;]*?AppServices\(', dotAll: true);
        expect(
          builder.hasMatch(src),
          isTrue,
          reason: 'MaterialApp.builder must wrap in AppServices',
        );
        expect(src, contains('AppServices.createRealFacilityRepository()'));
        expect(src, contains('AppServices.createRealLocationService()'));
        expect(src, isNot(contains('Fake')));
      },
    );
  });

  group('routes see the provider', () {
    testWidgets('a pushed FindHospitalPage with no explicit services', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = FakeFacilityRepository.empty();
      await tester.pumpWidget(
        _host(
          repo,
          (context) => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const FindHospitalPage()),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await _settle(tester);
      expect(find.byType(FindHospitalPage), findsOneWidget);
      expect(repo.callCount, 1);
    });

    testWidgets('FindHospitalPage inside a dialog', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = FakeFacilityRepository.empty();
      await tester.pumpWidget(
        _host(
          repo,
          (context) => showDialog<void>(
            context: context,
            builder: (_) => const Dialog.fullscreen(child: FindHospitalPage()),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await _settle(tester);
      expect(find.byType(FindHospitalPage), findsOneWidget);
      expect(repo.callCount, 1);
    });

    testWidgets('FindHospitalPage inside a bottom sheet', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = FakeFacilityRepository.empty();
      await tester.pumpWidget(
        _host(
          repo,
          (context) => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) =>
                const SizedBox(height: 800, child: FindHospitalPage()),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await _settle(tester);
      expect(find.byType(FindHospitalPage), findsOneWidget);
      expect(repo.callCount, 1);
    });
  });

  group('FindHospitalPage resolves services once', () {
    testWidgets('a provider swap does not re-point the open page', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final first = FakeFacilityRepository.empty();
      final second = FakeFacilityRepository.empty();
      final active = ValueNotifier<FakeFacilityRepository>(first);
      addTearDown(active.dispose);
      await tester.pumpWidget(
        ValueListenableBuilder<FakeFacilityRepository>(
          valueListenable: active,
          builder: (_, repo, _) => MaterialApp(
            theme: AppTheme.light,
            home: withFakeServices(
              const FindHospitalPage(),
              repository: repo,
              location: FakeLocationService(),
            ),
          ),
        ),
      );
      await _settle(tester);
      expect(first.callCount, 1);

      active.value = second;
      await _settle(tester);
      // No refetch from the swap itself.
      expect(first.callCount, 1);
      expect(second.callCount, 0);

      // A later user action still goes to the repository resolved at the start.
      await tester.ensureVisible(find.text('Expand to 30 km'));
      await tester.pump();
      await tester.tap(find.text('Expand to 30 km'));
      await _settle(tester);
      expect(first.callCount, 2);
      expect(second.callCount, 0);
    });
  });
}
