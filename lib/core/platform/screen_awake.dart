import 'package:flutter/services.dart';

/// Keep the screen on during an interview (Android FLAG_KEEP_SCREEN_ON).
///
/// Why: if the screen turns off mid-interview, Android stops background apps
/// from using the microphone. A tiny platform channel to MainActivity does
/// this without adding a package.
class ScreenAwake {
  static const _channel = MethodChannel('speakright/screen');

  static Future<void> set(bool on) async {
    try {
      await _channel.invokeMethod('keepOn', {'on': on});
    } on MissingPluginException {
      // tests / non-Android platforms: nothing to do
    } on PlatformException {
      // not critical; the interview still works while the screen is on
    }
  }
}
