import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Points the app at the local Firebase Emulator Suite instead of a real
/// project (docs/SETUP.md, "Firebase emulator").
///
/// Opt-in with `--dart-define=USE_FIREBASE_EMULATOR=true`. The flag is ignored
/// by release and profile builds, so a shipped build can never be redirected
/// (or silently fall back to an emulator that is not there).
///
/// `zmen-fc15b` is production. In emulator mode the app starts Firebase with
/// [demoOptions] and never names the production project by accident.
class FirebaseEmulatorConfig {
  const FirebaseEmulatorConfig({
    required this.host,
    this.authPort = 9099,
    this.firestorePort = 8080,
  });

  /// `10.0.2.2` is the Android emulator's alias for the host's `localhost`.
  /// Use `localhost` together with `adb reverse` on a physical device.
  static const defaultHost = '10.0.2.2';

  final String host;
  final int authPort;
  final int firestorePort;

  static const _enabled = bool.fromEnvironment('USE_FIREBASE_EMULATOR');
  static const _host = String.fromEnvironment('FIREBASE_EMULATOR_HOST');

  /// Dummy options for the emulator. The `demo-` prefix is what the Firebase
  /// CLI treats as an offline project; the keys are not credentials.
  static const demoOptions = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:000000000000:android:0000000000000000',
    messagingSenderId: '000000000000',
    projectId: demoProjectId,
  );

  /// The emulator settings for this build, or null for a normal build.
  static final FirebaseEmulatorConfig? active = resolve(
    enabled: _enabled,
    lockedBuild: kReleaseMode || kProfileMode,
    host: _host,
  );

  /// Pure decision logic, split out so it can be unit-tested.
  /// [lockedBuild] is true for release and profile builds, which ignore the flag.
  static FirebaseEmulatorConfig? resolve({
    required bool enabled,
    required bool lockedBuild,
    String host = '',
  }) {
    if (!enabled || lockedBuild) return null;
    return FirebaseEmulatorConfig(host: host.isEmpty ? defaultHost : host);
  }

  /// The only project emulator mode may run against.
  static const demoProjectId = 'demo-zmen';

  /// Throws unless [projectId] is [demoProjectId]. Pure, so it can be
  /// unit-tested; [connect] calls it before redirecting anything.
  static void verifyProject(String? projectId) {
    if (projectId != demoProjectId) {
      throw StateError(
        'Emulator mode requires the $demoProjectId project. Refusing to '
        'start Firebase under any other project.',
      );
    }
  }

  /// Starts Firebase against the emulator and returns the app in use.
  ///
  /// Order matters, and nothing may touch Auth or Firestore before this
  /// returns. Debug builds remove the native FirebaseInitProvider
  /// (`android/app/src/debug/AndroidManifest.xml`), so no `[DEFAULT]` app
  /// exists yet and `initializeApp(demoOptions)` creates it as `demo-zmen`.
  /// If some other app is already the default (for example a hot restart, or
  /// the provider coming back), the project check below rejects it before
  /// either service is redirected. A failure propagates and the caller stays
  /// "not ready", so the app never runs against production.
  Future<FirebaseApp> connect() async {
    FirebaseApp app;
    try {
      app = await Firebase.initializeApp(options: demoOptions);
    } on FirebaseException catch (e) {
      if (e.code != 'duplicate-app') rethrow;
      app = Firebase.app();
    }
    verifyProject(app.options.projectId);
    // Preserve the configured address: Android's automatic mapping replaces
    // loopback with 10.0.2.2, breaking adb reverse on physical phones.
    FirebaseFirestore.instanceFor(
      app: app,
    ).useFirestoreEmulator(host, firestorePort, automaticHostMapping: false);
    await FirebaseAuth.instanceFor(
      app: app,
    ).useAuthEmulator(host, authPort, automaticHostMapping: false);
    return app;
  }
}
