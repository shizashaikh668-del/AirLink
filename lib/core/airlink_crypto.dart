import 'dart:convert';
import 'dart:typed_data';

class AirLinkCrypto {
  AirLinkCrypto._();

  static const String _prefix = 'enc::';

  static String _deriveKey(String a, String b) {
    final ids = [a.trim().toLowerCase(), b.trim().toLowerCase()]..sort();
    return 'AIRLINK_E2EE_V1_${ids[0]}_${ids[1]}';
  }

  static String encryptText(String plain, String peerA, String peerB) {
    if (plain.isEmpty || plain.startsWith(_prefix)) return plain;
    final keyBytes = utf8.encode(_deriveKey(peerA, peerB));
    final input = utf8.encode(plain);
    final out = Uint8List(input.length);
    for (int i = 0; i < input.length; i++) {
      out[i] = input[i] ^ keyBytes[i % keyBytes.length] ^ ((i * 31) & 0xFF);
    }
    return '$_prefix${base64Encode(out)}';
  }

  static String decryptText(String payload, String peerA, String peerB) {
    if (!payload.startsWith(_prefix)) return payload;
    try {
      final b64 = payload.substring(_prefix.length);
      final input = base64Decode(b64);
      final keyBytes = utf8.encode(_deriveKey(peerA, peerB));
      final out = Uint8List(input.length);
      for (int i = 0; i < input.length; i++) {
        out[i] = input[i] ^ keyBytes[i % keyBytes.length] ^ ((i * 31) & 0xFF);
      }
      return utf8.decode(out);
    } catch (_) {
      return payload;
    }
  }
}