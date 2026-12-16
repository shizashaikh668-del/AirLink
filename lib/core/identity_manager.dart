import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_constants.dart';

class IdentityManager {
  IdentityManager._();

  static const String _keyAirLinkId = 'airlink_unique_id';
  static const String _keyDeviceName = 'airlink_device_name';
  static const String _keyBioStatus = 'airlink_bio';
  static const String _keyAvatarPath = 'airlink_avatar_path';
  static const String _keyRoomPin = 'airlink_room_pin';
  static const String _keyAutoReconnect = 'airlink_auto_reconnect';

  static final ValueNotifier<int> version = ValueNotifier<int>(0);

  static String _cachedId = '';
  static String _cachedName = 'Android Phone';
  static String _cachedBio = 'Offline P2P Ready • Instant Transfer';
  static String _cachedAvatarPath = '';
  static String _cachedPin = '';
  static bool _autoReconnect = true;

  static String get airLinkId => _cachedId;
  static String get deviceName => _cachedName;
  static String get bioStatus => _cachedBio;
  static String get avatarPath => _cachedAvatarPath;
  static String get roomPin => _cachedPin;
  static bool get autoReconnect => _autoReconnect;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    String? savedId = prefs.getString(_keyAirLinkId);

    if (savedId == null || savedId.isEmpty) {
      savedId = _generateUniqueId();
      await prefs.setString(_keyAirLinkId, savedId);
    }

    _cachedId = savedId;
    _cachedName = prefs.getString(_keyDeviceName) ?? 'Android Phone';
    _cachedBio =
        prefs.getString(_keyBioStatus) ?? 'Offline P2P Ready • Instant Transfer';
    _cachedAvatarPath = prefs.getString(_keyAvatarPath) ?? '';
    _cachedPin = prefs.getString(_keyRoomPin) ?? '';
    _autoReconnect = prefs.getBool(_keyAutoReconnect) ?? true;
  }

  static String _generateUniqueId() {
    final rand = Random.secure();
    final digits = (1000 + rand.nextInt(9000)).toString();
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final suffix =
        List.generate(3, (_) => chars[rand.nextInt(chars.length)]).join();
    return '${AppConstants.idPrefix}-$digits-$suffix';
  }

  static Future<void> setCustomAirLinkId(String customId) async {
    final clean = customId.trim().replaceAll(RegExp(r'\s+'), '');
    if (clean.isEmpty) return;
    _cachedId = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAirLinkId, clean);
    version.value++;
  }

  static Future<void> setDeviceName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _cachedName = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyDeviceName, trimmed);
    version.value++;
  }

  static Future<void> setBioStatus(String bio) async {
    final trimmed = bio.trim();
    _cachedBio =
        trimmed.isEmpty ? 'Offline P2P Ready • Instant Transfer' : trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyBioStatus, _cachedBio);
    version.value++;
  }

  static Future<void> setAvatarPath(String sourcePath) async {
    final clean = sourcePath.trim();
    if (clean.isEmpty) {
      _cachedAvatarPath = '';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyAvatarPath, '');
      version.value++;
      return;
    }

    String finalPath = clean;
    try {
      final srcFile = File(clean);
      if (await srcFile.exists()) {
        final avatarDir =
            Directory('/storage/emulated/0/Download/AirLink/.profile');
        if (!await avatarDir.exists()) {
          await avatarDir.create(recursive: true);
        }
        final ext = clean.contains('.') ? clean.split('.').last : 'jpg';
        final dest = File(
            '${avatarDir.path}/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext');
        await srcFile.copy(dest.path);
        finalPath = dest.path;
      }
    } catch (_) {}

    _cachedAvatarPath = finalPath;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAvatarPath, finalPath);
    version.value++;
  }

  static Future<void> setRoomPin(String pin) async {
    _cachedPin = pin.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyRoomPin, _cachedPin);
  }

  static Future<void> setAutoReconnect(bool enabled) async {
    _autoReconnect = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAutoReconnect, enabled);
  }

  static String buildQrPayload({String? localIp}) {
    return jsonEncode({
      'app': AppConstants.appName,
      'id': _cachedId,
      'name': _cachedName,
      'bio': _cachedBio,
      'ip': localIp ?? '',
      'pinRequired': _cachedPin.isNotEmpty,
    });
  }
}