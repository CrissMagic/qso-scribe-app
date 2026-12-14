import 'package:flutter/services.dart';

enum CloudNetworkStatus { wifi, connected, offline, unknown }

class CloudNetwork {
  const CloudNetwork();

  static const _methods = MethodChannel('qso_scribe/cloud_network');
  static const _events = EventChannel('qso_scribe/cloud_network_changes');

  Future<CloudNetworkStatus> current() async {
    try {
      final value = await _methods.invokeMethod<String>('current');
      return CloudNetworkStatus.values.asNameMap()[value] ??
          CloudNetworkStatus.unknown;
    } on PlatformException {
      return CloudNetworkStatus.unknown;
    } on MissingPluginException {
      return CloudNetworkStatus.unknown;
    }
  }

  Stream<void> get changes async* {
    try {
      await for (final _ in _events.receiveBroadcastStream()) {
        yield null;
      }
    } on PlatformException {
      // Request dispatch still checks the current status independently.
    } on MissingPluginException {
      // The Android app supplies the native network monitor.
    }
  }
}
