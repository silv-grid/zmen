import 'package:flutter/services.dart';

/// Opens the user's email app (Verify Email, ELE-135). Tests use a fake.
abstract class EmailAppOpener {
  /// Whether an email app was opened.
  Future<bool> open();
}

/// Asks `MainActivity` to launch the default email app's main screen.
class MethodChannelEmailAppOpener implements EmailAppOpener {
  const MethodChannelEmailAppOpener();

  static const channel = MethodChannel('zmen/email_app');

  @override
  Future<bool> open() async {
    try {
      return await channel.invokeMethod<bool>('openEmailApp') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
