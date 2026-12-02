import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/services/firebase_emulator.dart';

void main() {
  group('FirebaseEmulatorConfig.resolve', () {
    test('is off unless the flag is set', () {
      expect(
        FirebaseEmulatorConfig.resolve(enabled: false, lockedBuild: false),
        isNull,
      );
    });

    test('uses the Android emulator host and default ports when enabled', () {
      final config = FirebaseEmulatorConfig.resolve(
        enabled: true,
        lockedBuild: false,
      );
      expect(config, isNotNull);
      expect(config!.host, '10.0.2.2');
      expect(config.authPort, 9099);
      expect(config.firestorePort, 8080);
    });

    test('honours a custom host', () {
      final config = FirebaseEmulatorConfig.resolve(
        enabled: true,
        lockedBuild: false,
        host: 'localhost',
      );
      expect(config!.host, 'localhost');
    });

    test('release and profile builds ignore the flag', () {
      expect(
        FirebaseEmulatorConfig.resolve(
          enabled: true,
          lockedBuild: true,
          host: 'localhost',
        ),
        isNull,
      );
    });
  });

  test('demo options can never name the production project', () {
    expect(FirebaseEmulatorConfig.demoOptions.projectId, startsWith('demo-'));
    expect(FirebaseEmulatorConfig.demoOptions.projectId, isNot('zmen-fc15b'));
  });

  test('the flag is off by default in tests', () {
    expect(FirebaseEmulatorConfig.active, isNull);
  });

  group('FirebaseEmulatorConfig.verifyProject', () {
    test('accepts the demo project', () {
      expect(
        () => FirebaseEmulatorConfig.verifyProject('demo-zmen'),
        returnsNormally,
      );
    });

    test('rejects the production project', () {
      expect(
        () => FirebaseEmulatorConfig.verifyProject('zmen-fc15b'),
        throwsStateError,
      );
    });

    test('rejects a missing, empty or look-alike project id', () {
      for (final id in [null, '', 'demo-zmen2', 'Demo-Zmen', ' demo-zmen']) {
        expect(
          () => FirebaseEmulatorConfig.verifyProject(id),
          throwsStateError,
          reason: 'id: $id',
        );
      }
    });

    test('the error names the expected project, not the rejected one', () {
      try {
        FirebaseEmulatorConfig.verifyProject('zmen-fc15b');
        fail('should throw');
      } on StateError catch (e) {
        expect(e.message, contains('demo-zmen'));
        expect(e.message, isNot(contains('zmen-fc15b')));
      }
    });
  });
}
