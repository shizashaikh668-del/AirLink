import 'package:flutter/material.dart';
import '../components/airlink_top_bar.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';
import '../core/identity_manager.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AirLinkTopBar(title: 'Settings', showIdentityPill: false),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: AppTheme.cardDecoration(radius: 18),
            child: Row(
              children: [
                AppIcons.brandLogo(size: 52, borderRadius: 14),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        IdentityManager.deviceName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        IdentityManager.airLinkId,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.brandBlue,
                        ),
                      ),
                    ],
                  ),
                ),
                AppIcons.svg(AppIcons.qrBadge, size: 26, color: AppTheme.textPrimary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
