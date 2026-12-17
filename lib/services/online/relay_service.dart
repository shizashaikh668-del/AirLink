import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RelayPeerInfo {
  final String airId;
  final String name;
  final String lastSeen;
  final bool isOnline;

  const RelayPeerInfo({
    required this.airId,
    required this.name,
    required this.lastSeen,
    required this.isOnline,
  });

  factory RelayPeerInfo.fromJson(Map<String, dynamic> json) => RelayPeerInfo(
        airId: (json['airId'] as String? ?? '').trim(),
        name: (json['name'] as String? ?? 'AirLink User').trim(),
        lastSeen: (json['lastSeen'] as String? ?? '').trim(),
        isOnline: json['isOnline'] as bool? ?? false,
      );
}

class RelayService {
  RelayService._();
  static final RelayService instance = RelayService._();

  static const String _prefEnabledKey = 'airlink_online_fallback_enabled';
  static const String _prefUrlKey = 'airlink_online_relay_url';

  bool isOnlineFallbackEnabled = false;
  String relayBaseUrl = '';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    isOnlineFallbackEnabled = prefs.getBool(_prefEnabledKey) ?? false;
    relayBaseUrl = (prefs.getString(_prefUrlKey) ?? '').trim();
  }

  Future<void> setEnabled(bool enabled) async {
    isOnlineFallbackEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefEnabledKey, enabled);
  }

  Future<void> setRelayBaseUrl(String url) async {
    relayBaseUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUrlKey, relayBaseUrl);
  }

  bool get isConfigured => isOnlineFallbackEnabled && relayBaseUrl.isNotEmpty;

  Future<RelayPeerInfo?> lookupPeerByAirId(String airId) async {
    if (!isConfigured || airId.trim().isEmpty) return null;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final uri = Uri.parse('$relayBaseUrl/api/peers/${Uri.encodeComponent(airId.trim())}');
      final req = await client.getUrl(uri);
      final res = await req.close();
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      return RelayPeerInfo.fromJson(decoded);
    } catch (e) {
      debugPrint('RelayService lookupPeer error: $e');
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> pushOnlineMessage({
    required String fromAirId,
    required String fromName,
    required String toAirId,
    required String encryptedText,
    required String messageId,
  }) async {
    if (!isConfigured || toAirId.trim().isEmpty) return false;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final uri = Uri.parse('$relayBaseUrl/api/messages');
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'id': messageId,
        'fromId': fromAirId,
        'fromName': fromName,
        'toId': toAirId,
        'text': encryptedText,
        'timestamp': DateTime.now().toIso8601String(),
      }));
      final res = await req.close();
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (e) {
      debugPrint('RelayService pushOnlineMessage error: $e');
      return false;
    } finally {
      client.close(force: true);
    }
  }
}