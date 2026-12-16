import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';

class SonarPingService {
  SonarPingService._();

  static bool isSoundEnabled = true;
  static bool _initialized = false;
  static const int _sampleRate = 16000;

  // Tracks how many sweep passes each device address has triggered (1 -> 2 -> 3 max)
  static final Map<String, int> _deviceSweepPingCounts = {};

  static void resetEscalation() {
    _deviceSweepPingCounts.clear();
  }

  static Future<void> playRadarPing({int repeatCount = 1}) async {
    if (!isSoundEnabled) return;
    final clamped = repeatCount.clamp(1, 3);
    for (int p = 0; p < clamped; p++) {
      await _playSingleTit();
      if (p < clamped - 1) {
        await Future.delayed(const Duration(milliseconds: 140));
      }
    }
  }

  /// Called when the rotating radar sweep beam passes over a discovered device.
  /// 1st pass = 1 ping, 2nd pass = 2 pings, 3rd+ pass = 3 pings (capped at 3 in loop).
  static Future<void> onSweepHitDevice(String deviceKey) async {
    if (!isSoundEnabled) return;
    final current = _deviceSweepPingCounts[deviceKey] ?? 0;
    final nextCount = (current + 1).clamp(1, 3);
    _deviceSweepPingCounts[deviceKey] = nextCount;
    await playRadarPing(repeatCount: nextCount);
  }

  static Future<void> _playSingleTit() async {
    try {
      if (!_initialized) {
        await FlutterPcmSound.setup(
          sampleRate: _sampleRate,
          channelCount: 1,
        );
        _initialized = true;
      }

      // Crisp 105ms double-harmonic 'tit' sonar ping (980Hz -> 1480Hz)
      const double durationSec = 0.105;
      final int sampleCount = (_sampleRate * durationSec).round();
      final Int16List samples = Int16List(sampleCount);

      for (int i = 0; i < sampleCount; i++) {
        final double t = i / _sampleRate;
        final double progress = i / sampleCount;
        final double envelope = (progress < 0.08
            ? (progress / 0.08)
            : math.exp(-5.5 * (progress - 0.08)));
        final double freq = progress < 0.45 ? 980.0 : 1480.0;
        final double wave = math.sin(2 * math.pi * freq * t);
        samples[i] = (wave * envelope * 18000).round().clamp(-32767, 32767);
      }

      await FlutterPcmSound.feed(PcmArrayInt16.fromList(samples));
    } catch (_) {}
  }
}