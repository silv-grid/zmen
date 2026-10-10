import 'package:firebase_core/firebase_core.dart';

import '../../firebase_options.dart';
import 'firebase_emulator.dart';

/// Whether this build is pointed at a real Firebase project.
///
/// `firebase_options.dart` ships as a placeholder until someone runs
/// `flutterfire configure` (see docs/SETUP.md §1). Without this check the app
/// still *compiles*, but every Auth and Firestore call fails at runtime with
/// an opaque network error — which reads as a broken app rather than an
/// unfinished setup step.
///
/// Gating on it lets the UI say plainly that the backend is not connected,
/// and lets repositories return empty instead of throwing.
abstract final class FirebaseStatus {
  static bool _initialised = false;

  /// True once [ensureInitialised] has successfully started Firebase.
  static bool get isReady => _initialised;

  /// True when `flutterfire configure` has not been run yet.
  ///
  /// Reads the options for the platform actually in use rather than naming
  /// one: `firebase_options.dart` is gitignored and regenerated per teammate,
  /// and a configure run that excludes a platform emits no getter for it —
  /// hard-coding `.android` here would stop the app compiling for anyone who
  /// configured only iOS. `currentPlatform` throws on an unconfigured
  /// platform, which is itself the answer this getter wants.
  static bool get isPlaceholderConfig {
    try {
      return DefaultFirebaseOptions.currentPlatform.apiKey == 'REPLACE_ME';
    } catch (_) {
      return true;
    }
  }

  /// Starts Firebase unless the config is still the committed placeholder.
  /// Never throws: a failure here must not stop the app from launching.
  static Future<void> ensureInitialised() async {
    if (_initialised) return;
    // Emulator mode never reads firebase_options.dart and fails closed: if the
    // redirect throws, _initialised stays false and no repository touches
    // Firebase, so nothing can reach the production project.
    final emulator = FirebaseEmulatorConfig.active;
    if (emulator == null && isPlaceholderConfig) return;
    try {
      if (emulator != null) {
        await emulator.connect();
      } else {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      _initialised = true;
    } catch (_) {
      _initialised = false;
    }
  }

  /// Message shown wherever a backend-backed surface has nothing to show
  /// because the project was never configured.
  static const notConfiguredMessage =
      'Firebase is not connected yet. Run `flutterfire configure` in '
      'apps/mobile to enable accounts and saved results.';
}
