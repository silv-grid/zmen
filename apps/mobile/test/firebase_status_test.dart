import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/services/firebase_status.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'ensureInitialised never throws and stays not ready without a backend',
    () async {
      await FirebaseStatus.ensureInitialised();
      expect(FirebaseStatus.isReady, isFalse);
    },
  );

  // ELE-127: which project a build may run against.
  group('FirebaseStatus.verifyProject', () {
    test('emulator mode still refuses any project but demo-zmen', () {
      for (final id in ['zmen-dev', 'zmen-fc15b', null]) {
        for (final release in [false, true]) {
          expect(
            () => FirebaseStatus.verifyProject(
              id,
              emulator: true,
              releaseBuild: release,
            ),
            throwsStateError,
            reason: '$id, release: $release',
          );
        }
      }
      expect(
        () => FirebaseStatus.verifyProject(
          'demo-zmen',
          emulator: true,
          releaseBuild: false,
        ),
        returnsNormally,
      );
    });

    test('a non-emulator build accepts a configured dev project', () {
      for (final release in [false, true]) {
        expect(
          () => FirebaseStatus.verifyProject(
            'zmen-dev-1a2b3',
            emulator: false,
            releaseBuild: release,
          ),
          returnsNormally,
        );
      }
    });

    test('debug and profile builds refuse the production project', () {
      expect(FirebaseStatus.productionProjectId, 'zmen-fc15b');
      expect(
        () => FirebaseStatus.verifyProject(
          'zmen-fc15b',
          emulator: false,
          releaseBuild: false,
        ),
        throwsStateError,
      );
    });

    test('only a release build may run against the production project', () {
      expect(
        () => FirebaseStatus.verifyProject(
          'zmen-fc15b',
          emulator: false,
          releaseBuild: true,
        ),
        returnsNormally,
      );
    });

    test('a non-emulator build refuses a missing project id', () {
      for (final id in [null, '']) {
        expect(
          () => FirebaseStatus.verifyProject(
            id,
            emulator: false,
            releaseBuild: false,
          ),
          throwsStateError,
        );
      }
    });
  });

  test('the real-Firebase phone config never enables the emulator', () {
    final file = File('config/phone-real.example.json');
    expect(file.existsSync(), isTrue);
    final config = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(config, isNot(contains('USE_FIREBASE_EMULATOR')));
    expect(config, isNot(contains('FIREBASE_EMULATOR_HOST')));
    expect(config['AI_SERVER_URL'], startsWith('https://'));
  });
}
