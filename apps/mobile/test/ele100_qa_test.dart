// QA2 for ELE-100: behavioural check of the demo-zmen guard inside connect().
// test/ele95_qa_test.dart only checks the guard's position in the source text.
// ignore_for_file: depend_on_referenced_packages

import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/services/firebase_emulator.dart';

class _Core extends MockFirebaseApp {
  @override
  Future<List<CoreInitializeResponse>> initializeCore() async => [];

  @override
  Future<CoreInitializeResponse> initializeApp(
    String appName,
    CoreFirebaseOptions initializeAppRequest,
  ) async => CoreInitializeResponse(
    name: appName,
    options: initializeAppRequest,
    pluginConstants: {},
  );
}

class _RecordingAuth extends FirebaseAuthPlatform {
  int redirects = 0;

  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({
    String? languageCode,
    InternalUserDetails? currentUser,
  }) => this;

  @override
  Future<void> useAuthEmulator(String host, int port) async => redirects++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestFirebaseCoreHostApi.setUp(_Core());
  final auth = _RecordingAuth();
  FirebaseAuthPlatform.instance = auth;

  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('connect() refuses a default app that is not demo-zmen', () async {
    // Simulates the native FirebaseInitProvider (or a hot restart) having
    // already created [DEFAULT] under another project.
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'not-a-real-key',
        appId: '1:111111111111:android:1111111111111111',
        messagingSenderId: '111111111111',
        projectId: 'some-other-project',
      ),
    );

    await expectLater(
      FirebaseEmulatorConfig(host: '127.0.0.1').connect(),
      throwsA(isA<StateError>()),
    );
    expect(auth.redirects, 0, reason: 'Auth must not be redirected');
  });
}
