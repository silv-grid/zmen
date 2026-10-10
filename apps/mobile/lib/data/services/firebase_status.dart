import 'package:firebase_core/firebase_core.dart';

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
    // Emulator mode fails closed: if the redirect throws, _initialised stays
    // false and no repository touches Firebase, so nothing can reach the
    // production project.
    final emulator = FirebaseEmulatorConfig.active;
    try {
      if (emulator != null) {
        await emulator.connect();
      } else {
        await Firebase.initializeApp();
      }
      _initialised = true;
    } catch (_) {
      _initialised = false;
    }
  }

  /// Message shown wherever a backend-backed surface has nothing to show
  /// because the project was never configured.
  static const notConfiguredMessage =
      'Firebase is not connected yet. Add android/app/google-services.json '
      '(flutterfire configure) to enable accounts and saved results.';
}
