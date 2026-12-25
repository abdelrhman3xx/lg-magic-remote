import 'package:flutter/services.dart';

class PlatformBridge {
  PlatformBridge._();

  static const MethodChannel _channel = MethodChannel('com.home.lgremote/platform');

  static Future<String?> getAppDataDir() async {
    try {
      return await _channel.invokeMethod<String>('getAppDataDir');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<void> acquireMulticastLock() async {
    try {
      await _channel.invokeMethod<bool>('acquireMulticastLock');
    } on MissingPluginException {
      // Ignore on non-Android platforms or tests.
    } on PlatformException {
      // Best-effort only.
    }
  }

  static Future<void> releaseMulticastLock() async {
    try {
      await _channel.invokeMethod<bool>('releaseMulticastLock');
    } on MissingPluginException {
      // Ignore on non-Android platforms or tests.
    } on PlatformException {
      // Best-effort only.
    }
  }

  static Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod<bool>(
        'setKeepScreenOn',
        <String, dynamic>{'enabled': enabled},
      );
    } on MissingPluginException {
      // Ignore on platforms without the handler.
    } on PlatformException {
      // Best-effort only.
    }
  }
}
