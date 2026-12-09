import 'dart:io';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  PermissionService._();
  static final PermissionService instance = PermissionService._();

  /// Requests all required Bluetooth, Wi-Fi, Location, Microphone, and Storage
  /// permissions on startup across Android and iOS.
  Future<Map<Permission, PermissionStatus>> requestAllStartupPermissions() async {
    final permissions = <Permission>[
      Permission.bluetooth,
      Permission.bluetoothAdvertise,
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
      Permission.location,
      if (Platform.isAndroid) Permission.nearbyWifiDevices,
      Permission.microphone,
      Permission.storage,
    ];

    final results = <Permission, PermissionStatus>{};
    for (final permission in permissions) {
      try {
        results[permission] = await permission.request();
      } catch (_) {
        // Ignore permissions unsupported on the current OS API level.
      }
    }
    return results;
  }

  Future<bool> hasMicrophonePermission() async {
    final status = await Permission.microphone.status;
    if (status.isGranted) return true;
    final requested = await Permission.microphone.request();
    return requested.isGranted;
  }
}
