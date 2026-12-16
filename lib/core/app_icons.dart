import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class AppIcons {
  AppIcons._();

  // Brand Logo PNG Path
  static const String brandLogoPath = 'assets/icons/actions/airlink_logo.png';

  // Bottom Navigation Icons
  static const String home = 'assets/icons/nav/home.svg';
  static const String transfer = 'assets/icons/nav/transfer.svg';
  static const String files = 'assets/icons/nav/files.svg';
  static const String chats = 'assets/icons/nav/chats.svg';
  static const String settings = 'assets/icons/nav/settings.svg';

  // Action & Header Icons
  static const String airlinkLogo = 'assets/icons/actions/airlink_logo.svg';
  static const String qrBadge = 'assets/icons/actions/qr_badge.svg';
  static const String qrScan = 'assets/icons/actions/qr_scan.svg';
  static const String groupAdd = 'assets/icons/actions/group_add.svg';
  static const String search = 'assets/icons/actions/search.svg';
  static const String radarPulse = 'assets/icons/actions/radar_pulse.svg';
  static const String videoCall = 'assets/icons/actions/video_call.svg';
  static const String voiceCall = 'assets/icons/actions/voice_call.svg';
  static const String chatBubble = 'assets/icons/actions/chat_bubble.svg';
  static const String voiceWave = 'assets/icons/actions/voice_wave.svg';
  static const String copy = 'assets/icons/actions/copy.svg';
  static const String send = 'assets/icons/actions/send.svg';

  // Category Icons
  static const String videos = 'assets/icons/categories/videos.svg';
  static const String gallery = 'assets/icons/categories/gallery.svg';
  static const String music = 'assets/icons/categories/music.svg';
  static const String apps = 'assets/icons/categories/apps.svg';
  static const String docs = 'assets/icons/categories/docs.svg';

  /// Brand Logo Widget Helper (Glowing Cyber Radar Emblem)
  static Widget brandLogo({double size = 32, double borderRadius = 10}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0D6EFD), Color(0xFF06B6D4)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          Icons.radar_rounded,
          size: size * 0.64,
          color: Colors.white,
        ),
      ),
    );
  }

  /// SVG Icon Helper
  static Widget svg(
    String assetPath, {
    double size = 22,
    Color color = Colors.white,
  }) {
    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
