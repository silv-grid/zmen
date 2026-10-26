import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_emulator.dart';

/// Whether this build is connected to a Firebase project.
///
/// Android reads its project config from the gitignored
/// `android/app/google-services.json` (docs/SETUP.md §1), so no Dart file with
/// keys is needed and a fresh clone analyzes and tests without any setup. If
/// the native config is missing, `Firebase.initializeApp` throws; we catch it
/// and stay "not ready" so the UI can say plainly that the backend is not
/// connected, and repositories return empty instead of throwing.
abstract final class FirebaseStatus {
  static bool _initialised = false;

  /// True once [ensureInitialised] has successfully started Firebase.
  static bool get isReady => _initialised;

  /// Starts Firebase from the native Android config, or the emulator.
  /// Never throws: a failure here must not stop the app from launching.
  static Future<void> ensureInitialised() async {
    if (_initialised) return;
    // Both paths fail closed: if the redirect or the project check throws,
    // _initialised stays false and no repository touches Firebase, so a
    // debug or profile build can never read or write production.
    final emulator = FirebaseEmulatorConfig.active;
    try {
      final FirebaseApp app;
      if (emulator != null) {
        app = await emulator.connect();
      } else {
        app = await Firebase.initializeApp();
      }
      verifyProject(
        app.options.projectId,
        emulator: emulator != null,
        releaseBuild: kReleaseMode,
      );
      _initialised = true;
    } catch (_) {
      _initialised = false;
    }
  }

  /// The production project. Only release builds may run against it.
  static const productionProjectId = 'zmen-fc15b';

  /// Throws unless this build may run against [projectId]. Pure, so it can be
  /// unit-tested; [ensureInitialised] calls it before reporting ready.
  ///
  /// Emulator builds accept only [FirebaseEmulatorConfig.demoProjectId].
  /// Other builds accept any configured project (for example the dev project
  /// `zmen-live`, docs/REAL_FIREBASE.md), except that debug and profile
  /// builds refuse [productionProjectId].
  static void verifyProject(
    String? projectId, {
    required bool emulator,
    required bool releaseBuild,
  }) {
    if (emulator) {
      FirebaseEmulatorConfig.verifyProject(projectId);
      return;
    }
    if (projectId == null || projectId.isEmpty) {
      throw StateError('No Firebase project is configured.');
    }
    if (projectId == productionProjectId && !releaseBuild) {
      throw StateError(
        'Debug and profile builds must not use the production project '
        '$productionProjectId. Configure a dev project instead '
        '(docs/REAL_FIREBASE.md).',
      );
    }
  }

  /// Message shown wherever a backend-backed surface has nothing to show
  /// because the project was never configured.
  static const notConfiguredMessage =
      'Firebase is not connected yet. Add android/app/google-services.json '
      '(flutterfire configure) to enable accounts and saved results.';
}
