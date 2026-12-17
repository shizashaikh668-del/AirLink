import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationService {
  NotificationService._();

  static const MethodChannel _channel =
      MethodChannel('com.sajid.airlink/notifications');
  static const String _prefKey = 'airlink_notifications_enabled';

  static bool isEnabled = true;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    isEnabled = prefs.getBool(_prefKey) ?? true;
    if (Platform.isAndroid && isEnabled) {
      await Permission.notification.request();
    }
  }

  static Future<void> setEnabled(bool enabled) async {
    isEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, enabled);
    if (enabled && Platform.isAndroid) {
      await Permission.notification.request();
    }
  }

  static Future<void> show({
    required String title,
    required String body,
    String? peerId,
    bool playAlertSound = false,
  }) async {
    if (playAlertSound) {
      try {
        await SystemSound.play(SystemSoundType.alert);
      } catch (_) {}
    }
    if (!isEnabled || !Platform.isAndroid) return;
    try {
      if (peerId != null && peerId.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final isMuted = prefs.getBool('airlink_peer_${peerId}_muted') ?? false;
        final isBlocked =
            prefs.getBool('airlink_peer_${peerId}_blocked') ?? false;
        if (isMuted || isBlocked) return;
      }
      await _channel.invokeMethod('showNotification', {
        'id': DateTime.now().millisecondsSinceEpoch.remainder(100000),
        'title': title,
        'body': body,
      });
    } catch (e) {
      debugPrint('NotificationService show error: $e');
    }
  }

  static Future<void> showTransferProgress({
    required int id,
    required String title,
    required String body,
    required int progressPercent,
  }) async {
    if (!isEnabled || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('showProgress', {
        'id': id,
        'title': title,
        'body': body,
        'progress': progressPercent.clamp(0, 100),
        'max': 100,
      });
    } catch (_) {}
  }

  static Future<void> cancelNotification(int id) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('cancelNotification', {'id': id});
    } catch (_) {}
  }

  static Future<void> setWakeLock(bool enable) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('setWakeLock', {'enable': enable});
    } catch (_) {}
  }
}