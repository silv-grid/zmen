// QA2 for ELE-127: the project guard in FirebaseStatus, end to end through
// ensureInitialised with a mocked native core, plus the real-Firebase phone
// config, its gitignore entry and the user guide.
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';

import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/services/firebase_emulator.dart';
import 'package:zmen_mobile/data/services/firebase_status.dart';

/// Native core that reports a `[DEFAULT]` app created from
/// google-services.json under [projectId], like the FirebaseInitProvider does.
class _Core extends MockFirebaseApp {
  String projectId = '';

  @override
  Future<List<CoreInitializeResponse>> initializeCore() async => [
    CoreInitializeResponse(
      name: defaultFirebaseAppName,
      options: CoreFirebaseOptions(
        apiKey: 'not-a-real-key',
        appId: '1:111111111111:android:1111111111111111',
        messagingSenderId: '111111111111',
        projectId: projectId,
      ),
      pluginConstants: {},
    ),
  ];
}

/// Forgets every app so the next initializeApp() asks the native core again.
void _resetCore() {
  MethodChannelFirebase.appInstances = {};
  MethodChannelFirebase.isCoreInitialized = false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final core = _Core();
  TestFirebaseCoreHostApi.setUp(core);

  // FirebaseStatus caches success, so every not-ready case runs before the
  // single ready case at the end of this group.
  group('ensureInitialised (non-emulator debug build)', () {
    setUp(_resetCore);

    test('this test build is a non-emulator debug build', () {
      expect(FirebaseEmulatorConfig.active, isNull);
    });

    test('stays not ready when the native app has no project id', () async {
      core.projectId = '';
      await FirebaseStatus.ensureInitialised();
      expect(FirebaseStatus.isReady, isFalse);
    });

    test('stays not ready when the native app is production', () async {
      core.projectId = FirebaseStatus.productionProjectId;
      await FirebaseStatus.ensureInitialised();
      expect(FirebaseStatus.isReady, isFalse);
    });

    test('becomes ready against the dev project zmen-live', () async {
      core.projectId = 'zmen-live';
      await FirebaseStatus.ensureInitialised();
      expect(FirebaseStatus.isReady, isTrue);
    });
  });

  group('verifyProject edge cases', () {
    void refused(String? id, {required bool emulator, required bool release}) {
      expect(
        () => FirebaseStatus.verifyProject(
          id,
          emulator: emulator,
          releaseBuild: release,
        ),
        throwsStateError,
        reason: '$id, emulator: $emulator, release: $release',
      );
    }

    void accepted(String? id, {required bool emulator, required bool release}) {
      expect(
        () => FirebaseStatus.verifyProject(
          id,
          emulator: emulator,
          releaseBuild: release,
        ),
        returnsNormally,
        reason: '$id, emulator: $emulator, release: $release',
      );
    }

    test('emulator mode accepts demo-zmen in every build flavour', () {
      accepted('demo-zmen', emulator: true, release: false);
      accepted('demo-zmen', emulator: true, release: true);
    });

    test('emulator mode refuses other demo projects and look-alikes', () {
      for (final id in ['demo-other', 'DEMO-ZMEN', ' demo-zmen', '', null]) {
        refused(id, emulator: true, release: false);
      }
    });

    test('emulator mode refuses zmen-live', () {
      refused('zmen-live', emulator: true, release: false);
    });

    test('release builds still refuse a missing project', () {
      refused(null, emulator: false, release: true);
      refused('', emulator: false, release: true);
    });

    test('debug and profile builds accept zmen-live', () {
      accepted('zmen-live', emulator: false, release: false);
    });

    test('the error message points at the guide and never at production', () {
      try {
        FirebaseStatus.verifyProject(
          'zmen-fc15b',
          emulator: false,
          releaseBuild: false,
        );
        fail('production was accepted in a debug build');
      } on StateError catch (e) {
        expect(e.message, contains('docs/REAL_FIREBASE.md'));
      }
    });
  });

  group('config/phone-real.example.json', () {
    final config =
        jsonDecode(File('config/phone-real.example.json').readAsStringSync())
            as Map<String, dynamic>;

    test('holds only the AI server URL and an empty key', () {
      expect(config.keys.toSet(), {'AI_SERVER_URL', 'AI_SERVER_API_KEY'});
      expect(config['AI_SERVER_API_KEY'], '');
    });

    test('the URL is an https placeholder, not a real host', () {
      final url = Uri.parse(config['AI_SERVER_URL'] as String);
      expect(url.scheme, 'https');
      expect(url.host, endsWith('.example.com'));
    });
  });

  group('.gitignore', () {
    late Directory repo;

    setUpAll(() {
      // A throwaway repo with only the project's .gitignore, so the check
      // works from an export without a .git folder too.
      repo = Directory.systemTemp.createTempSync('ele127_gitignore');
      File('../../.gitignore').copySync('${repo.path}/.gitignore');
      final init = Process.runSync('git', ['init', '-q', repo.path]);
      expect(init.exitCode, 0, reason: '${init.stderr}');
    });

    tearDownAll(() => repo.deleteSync(recursive: true));

    bool ignored(String path) {
      final result = Process.runSync('git', [
        '-C',
        repo.path,
        'check-ignore',
        '-q',
        '--no-index',
        path,
      ]);
      expect(result.exitCode, anyOf(0, 1), reason: '${result.stderr}');
      return result.exitCode == 0;
    }

    test('ignores the real phone config and the Firebase secrets', () {
      expect(ignored('apps/mobile/config/phone-real.json'), isTrue);
      expect(ignored('apps/mobile/android/app/google-services.json'), isTrue);
      expect(ignored('apps/mobile/lib/firebase_options.dart'), isTrue);
    });

    test('keeps the example config tracked', () {
      expect(ignored('apps/mobile/config/phone-real.example.json'), isFalse);
    });
  });

  group('docs/REAL_FIREBASE.md', () {
    final lines = File('../../docs/REAL_FIREBASE.md').readAsLinesSync();

    test('never tells the user to commit or stage a secret file', () {
      for (final line in lines) {
        expect(line, isNot(contains('git add')));
        if (line.toLowerCase().contains('commit')) {
          expect(line, startsWith('Never commit'), reason: line);
        }
      }
    });

    test('never targets production in a command', () {
      for (final line in lines) {
        expect(line, isNot(contains('--project zmen-fc15b')), reason: line);
        expect(line, isNot(contains('--project=zmen-fc15b')), reason: line);
      }
    });

    test('deploys rules and indexes to zmen-live only', () {
      expect(
        lines,
        contains(
          'firebase deploy --only firestore:rules,firestore:indexes '
          '--project zmen-live',
        ),
      );
    });

    test('docs/SETUP.md links the guide', () {
      expect(
        File('../../docs/SETUP.md').readAsStringSync(),
        contains('](REAL_FIREBASE.md)'),
      );
    });
  });
}
