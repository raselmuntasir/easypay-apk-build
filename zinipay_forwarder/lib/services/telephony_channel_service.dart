import 'dart:async';
import 'package:flutter/services.dart';
import '../core/config/app_config.dart';

typedef SmsStreamHandler = void Function(Map<String, dynamic> data);

class TelephonyChannelService {
  static const MethodChannel _methodChannel = MethodChannel(AppConfig.methodChannelName);
  static const EventChannel _smsEventChannel = EventChannel(AppConfig.smsEventChannelName);
  static const EventChannel _notifEventChannel = EventChannel(AppConfig.notificationEventChannelName);

  StreamSubscription? _smsSubscription;
  StreamSubscription? _notifSubscription;

  void startListening(SmsStreamHandler onSmsReceived) {
    try {
      _smsSubscription = _smsEventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (event is Map) {
            final data = Map<String, dynamic>.from(event);
            onSmsReceived(data);
          }
        },
        onError: (dynamic error) {},
      );
    } catch (_) {}
  }

  void startListeningNotifications(Function(Map<String, dynamic> data) onNotification) {
    try {
      _notifSubscription = _notifEventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (event is Map) {
            final data = Map<String, dynamic>.from(event);
            onNotification(data);
          }
        },
        onError: (dynamic error) {},
      );
    } catch (_) {}
  }

  Future<bool> startForegroundService() async {
    try {
      final res = await _methodChannel.invokeMethod<bool>('startForegroundService');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> stopForegroundService() async {
    try {
      final res = await _methodChannel.invokeMethod<bool>('stopForegroundService');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestBatteryOptimization() async {
    try {
      await _methodChannel.invokeMethod('requestBatteryOptimization');
    } catch (_) {}
  }

  /// Queries hardware, battery %, charger, temperature, and RAM
  Future<Map<dynamic, dynamic>> getDeviceTelemetry() async {
    try {
      final res = await _methodChannel.invokeMethod<Map<dynamic, dynamic>>('getDeviceTelemetry');
      return res ?? {};
    } catch (_) {
      return {};
    }
  }

  /// Text-To-Speech announcement in Bengali
  Future<void> speakBengali(String text) async {
    try {
      await _methodChannel.invokeMethod('speakBengali', {'text': text});
    } catch (_) {}
  }

  /// Checks if RECEIVE_SMS & READ_SMS runtime permissions are granted
  Future<bool> isSmsPermissionGranted() async {
    try {
      final res = await _methodChannel.invokeMethod<bool>('isSmsPermissionGranted');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Requests Android runtime RECEIVE_SMS, READ_SMS & READ_PHONE_STATE permissions
  Future<bool> requestSmsPermissions() async {
    try {
      final res = await _methodChannel.invokeMethod<bool>('requestSmsPermissions');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens Android App Info settings (needed on Android 13-15 for Allow Restricted Settings)
  Future<void> openAppSettings() async {
    try {
      await _methodChannel.invokeMethod('openAppSettings');
    } catch (_) {}
  }

  /// Checks if NotificationListenerService has user permission
  Future<bool> isNotificationListenerEnabled() async {
    try {
      final res = await _methodChannel.invokeMethod<bool>('isNotificationListenerEnabled');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens Android Settings screen to grant Notification Access
  Future<void> openNotificationListenerSettings() async {
    try {
      await _methodChannel.invokeMethod('openNotificationListenerSettings');
    } catch (_) {}
  }

  /// Reads recent historical SMS from device inbox (missed SMS resync)
  Future<List<Map<String, dynamic>>> readRecentSms({int minutes = 60}) async {
    try {
      final res = await _methodChannel.invokeListMethod<Map>('readRecentSms', {'minutes': minutes});
      return res?.map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  /// Launch Android Package Installer for downloaded APK (with package + SHA-256 verification in MainActivity)
  Future<bool> installApk(String filePath, {String? expectedSha256}) async {
    try {
      final res = await _methodChannel.invokeMethod<bool>('installApk', {
        'filePath': filePath,
        if (expectedSha256 != null && expectedSha256.isNotEmpty) 'expectedSha256': expectedSha256,
      });
      return res ?? false;
    } catch (e) {
      return false;
    }
  }

  void stopListening() {
    _smsSubscription?.cancel();
    _smsSubscription = null;
  }

  void stopListeningNotifications() {
    _notifSubscription?.cancel();
    _notifSubscription = null;
  }
}
