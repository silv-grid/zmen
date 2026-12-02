// ELE-95 QA: emulator mode must only ever run under the demo-zmen project.
// Plain file reads, paths relative to apps/mobile (the test runner's cwd).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/services/firebase_emulator.dart';

String _read(String path) => File(path).readAsStringSync();

String _noComments(String xml) =>
    xml.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');

void main() {
  group('verifyProject edge cases', () {
    test('rejects look-alike and padded ids', () {
      final ids = <String?>[
        'zmen-fc15b ',
        ' zmen-fc15b',
        'DEMO-ZMEN',
        'demo-zmen-x',
        'demo-zmen ',
        'demo-zmen\n',
        'demo_zmen',
        'demo-zmen​',
        'demo-',
        'demo',
        'zmen-fc15b-demo-zmen',
        'x' * 10000,
        'demo-zmen' * 100,
      ];
      for (final id in ids) {
        expect(
          () => FirebaseEmulatorConfig.verifyProject(id),
          throwsStateError,
          reason: 'id: ${id == null ? 'null' : id.length > 40 ? '<long>' : id}',
        );
      }
    });

    test('accepts exactly demo-zmen and nothing else', () {
      expect(
        () => FirebaseEmulatorConfig.verifyProject('demo-zmen'),
        returnsNormally,
      );
      expect(FirebaseEmulatorConfig.demoProjectId, 'demo-zmen');
    });

    test('the thrown error is a StateError, not an Exception swallowed later',
        () {
      expect(
        () => FirebaseEmulatorConfig.verifyProject('zmen-fc15b'),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('config wiring', () {
    test('demoOptions uses the guarded project id', () {
      expect(
        FirebaseEmulatorConfig.demoOptions.projectId,
        FirebaseEmulatorConfig.demoProjectId,
      );
      expect(
        () => FirebaseEmulatorConfig.verifyProject(
          FirebaseEmulatorConfig.demoOptions.projectId,
        ),
        returnsNormally,
      );
    });

    test('release and profile ignore the flag even with a custom host', () {
      for (final host in ['', 'localhost', '10.0.2.2']) {
        expect(
          FirebaseEmulatorConfig.resolve(
            enabled: true,
            lockedBuild: true,
            host: host,
          ),
          isNull,
          reason: 'host: "$host"',
        );
      }
    });

    test('debug build with the flag resolves to a config', () {
      expect(
        FirebaseEmulatorConfig.resolve(enabled: true, lockedBuild: false),
        isNotNull,
      );
    });
  });

  group('manifests', () {
    final debug = _noComments(_read('android/app/src/debug/AndroidManifest.xml'));
    final main = _noComments(_read('android/app/src/main/AndroidManifest.xml'));
    final profile =
        _noComments(_read('android/app/src/profile/AndroidManifest.xml'));

    test('debug manifest removes FirebaseInitProvider', () {
      expect(
        debug,
        contains('xmlns:tools="http://schemas.android.com/tools"'),
      );
      final provider = RegExp(
        r'<provider\b[^>]*?/>',
        dotAll: true,
      ).allMatches(debug).map((m) => m.group(0)!).where(
            (p) => p.contains('com.google.firebase.provider.FirebaseInitProvider'),
          );
      expect(provider, hasLength(1));
      expect(provider.single, contains('tools:node="remove"'));
    });

    test('debug manifest keeps the cleartext network security config', () {
      expect(
        debug,
        contains('android:networkSecurityConfig="@xml/network_security_config"'),
      );
    });

    test('main and profile manifests do not remove the provider', () {
      for (final m in [main, profile]) {
        expect(m, isNot(contains('FirebaseInitProvider')));
        expect(m, isNot(contains('tools:node="remove"')));
      }
    });
  });

  group('connect() source order', () {
    final src = _read('lib/data/services/firebase_emulator.dart')
        .replaceAll(RegExp(r'//.*'), '');

    test('verifyProject is called before either emulator redirect', () {
      final verify = src.indexOf('verifyProject(app.options.projectId)');
      final firestore = src.indexOf('.useFirestoreEmulator(');
      final auth = src.indexOf('.useAuthEmulator(');
      expect(verify, isNonNegative, reason: 'guard call missing');
      expect(firestore, isNonNegative);
      expect(auth, isNonNegative);
      expect(verify, lessThan(firestore));
      expect(verify, lessThan(auth));
    });

    test('no service instance is created before the guard', () {
      final verify = src.indexOf('verifyProject(app.options.projectId)');
      final connect = src.indexOf('Future<FirebaseApp> connect()');
      expect(connect, isNonNegative);
      final before = src.substring(connect, verify);
      expect(before, isNot(contains('FirebaseFirestore')));
      expect(before, isNot(contains('FirebaseAuth')));
      expect(before, isNot(contains('instanceFor')));
    });

    test('guard sits after the app is obtained and is inside connect()', () {
      final verify = src.indexOf('verifyProject(app.options.projectId)');
      final init = src.indexOf('Firebase.initializeApp(options: demoOptions)');
      expect(init, isNonNegative);
      expect(init, lessThan(verify));
    });
  });
}
