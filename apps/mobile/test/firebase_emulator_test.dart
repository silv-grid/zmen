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
}
