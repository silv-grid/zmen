// Exercise the installed FlutterFire wrappers, mocking only native services.
// These platform test helpers already ship with the Firebase dependencies.
// ignore_for_file: depend_on_referenced_packages

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/services/firebase_emulator.dart';

class _DemoCore extends MockFirebaseApp {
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
  String? host;
  int? port;

  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({
    String? languageCode,
    InternalUserDetails? currentUser,
  }) => this;

  @override
  Future<void> useAuthEmulator(String host, int port) async {
    this.host = host;
    this.port = port;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestFirebaseCoreHostApi.setUp(_DemoCore());
  final auth = _RecordingAuth();
  FirebaseAuthPlatform.instance = auth;

  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  for (final host in ['127.0.0.1', 'localhost', '10.0.2.2']) {
    test('Android connection preserves configured host $host', () async {
      final app = await FirebaseEmulatorConfig(host: host).connect();
      expect(app.options.projectId, 'demo-zmen');
      expect(auth.host, host);
      expect(auth.port, 9099);
      expect(
        FirebaseFirestore.instanceFor(app: app).settings.host,
        '$host:8080',
      );
      expect(
        FirebaseFirestore.instanceFor(app: app).settings.sslEnabled,
        false,
      );
    });
  }
}
