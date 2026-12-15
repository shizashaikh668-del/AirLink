import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';

class SonarPingService {
  SonarPingService._();

  static bool isSoundEnabled = true;
  static bool _initialized = false;
  static const int _sampleRate = 16000;

  static Future<void> playRadarPing() async {
    if (!isSoundEnabled) return;
    try {
      if (!_initialized) {
        await FlutterPcmSound.setup(
          sampleRate: _sampleRate,
          channelCount: 1,
        );
        _initialized = true;
      }

      // Generate a crisp 110ms double-harmonic 'tit' sonar ping (980Hz -> 1480Hz)
      const double durationSec = 0.11;
      final int sampleCount = (_sampleRate * durationSec).round();
      final Int16List samples = Int16List(sampleCount);

      for (int i = 0; i < sampleCount; i++) {
        final double t = i / _sampleRate;
        final double progress = i / sampleCount;
        // Fast attack, smooth exponential decay envelope
        final double envelope =
            (progress < 0.08 ? (progress / 0.08) : math.exp(-5.5 * (progress - 0.08)));
        final double freq = progress < 0.45 ? 980.0 : 1480.0;
        final double wave = math.sin(2 * math.pi * freq * t);
        samples[i] = (wave * envelope * 18000).round().clamp(-32767, 32767);
      }

      await FlutterPcmSound.feed(PcmArrayInt16.fromList(samples));
    } catch (_) {}
  }
}