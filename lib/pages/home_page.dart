import 'package:flutter/material.dart';
import '../components/airlink_top_bar.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';

class HomePage extends StatelessWidget {
  final ValueChanged<int> onSwitchTab;

  const HomePage({super.key, required this.onSwitchTab});

  @override
  Widget build(BuildContext context) {
    final categories = [
      {'label': 'Videos', 'icon': AppIcons.videos, 'color': const Color(0xFF0D6EFD)},
      {'label': 'Gallery', 'icon': AppIcons.gallery, 'color': const Color(0xFF22C55E)},
      {'label': 'Music', 'icon': AppIcons.music, 'color': const Color(0xFFF59E0B)},
      {'label': 'Apps', 'icon': AppIcons.apps, 'color': const Color(0xFF8B5CF6)},
      {'label': 'Docs', 'icon': AppIcons.docs, 'color': const Color(0xFFEC4899)},
    ];

    return Scaffold(
      appBar: AirLinkTopBar(
        actions: [
          IconButton(
            onPressed: () {},
            icon: AppIcons.svg(AppIcons.qrScan, size: 20),
            tooltip: 'Scan QR',
          ),
          IconButton(
            onPressed: () {},
            icon: AppIcons.svg(AppIcons.groupAdd, size: 20),
            tooltip: 'Group Room',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Nearby Radar Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: AppTheme.cardDecoration(radius: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0x1F0D6EFD),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: AppIcons.svg(
                        AppIcons.radarPulse,
                        size: 22,
                        color: AppTheme.brandBlue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nearby Radar',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Scanning offline Wi-Fi Direct peers...',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.statusGreenBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Active',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.statusGreen,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => onSwitchTab(1),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.brandBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: AppIcons.svg(AppIcons.send, size: 16),
                        label: const Text('Send Files', style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => onSwitchTab(1),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: AppTheme.cardBorder),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: AppIcons.svg(AppIcons.qrBadge, size: 16),
                        label: const Text('Receive', style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Quick Categories
          const Text(
            'Quick Share',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: categories.map((cat) {
              final color = cat['color'] as Color;
              return GestureDetector(
                onTap: () => onSwitchTab(1),
                child: Column(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: AppTheme.cardDecoration(radius: 16),
                      child: Center(
                        child: AppIcons.svg(
                          cat['icon'] as String,
                          size: 24,
                          color: color,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      cat['label'] as String,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),

          // Recent Activity Section
          const Text(
            'Recent Activity',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: AppTheme.cardDecoration(radius: 16),
            child: const Column(
              children: [
                Icon(Icons.swap_horiz_rounded, size: 32, color: AppTheme.textMuted),
                SizedBox(height: 8),
                Text(
                  'No offline transfers yet',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Tap Send Files or Scan QR to connect without internet',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
