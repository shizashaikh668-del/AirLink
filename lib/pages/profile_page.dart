import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../components/airlink_top_bar.dart';
import '../components/qr_connect_sheet.dart';
import '../core/app_theme.dart';
import '../core/identity_manager.dart';
import '../services/offline/p2p_service.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final P2PService _p2p = P2PService.instance;

  @override
  void initState() {
    super.initState();
    _p2p.addListener(_onUpdate);
    IdentityManager.version.addListener(_onUpdate);
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _p2p.removeListener(_onUpdate);
    IdentityManager.version.removeListener(_onUpdate);
    super.dispose();
  }

  String _initialsFor(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return 'AL';
    final parts = clean.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return clean.substring(0, math.min(2, clean.length)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final totalFiles = _p2p.transferHistory.length;
    final totalChats = _p2p.chatThreads.length;
    final pendingCount = _p2p.chatMessages
        .where((m) => m.isMe && m.status == 'pending')
        .length;

    return Scaffold(
      appBar: const AirLinkTopBar(title: 'Profile', showIdentityPill: false),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          // Profile Hero Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: AppTheme.cardDecoration(radius: 22),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0D6EFD), Color(0xFF38BDF8)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          _initialsFor(IdentityManager.deviceName),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            IdentityManager.deviceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 5),
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(
                                ClipboardData(text: IdentityManager.airLinkId),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Copied ID: ${IdentityManager.airLinkId}',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                  backgroundColor: const Color(0xFF1E293B),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0x1F0D6EFD),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppTheme.brandBlue
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'ID: ${IdentityManager.airLinkId}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF60A5FA),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(Icons.copy_rounded,
                                      size: 13, color: Color(0xFF60A5FA)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            AirLinkTopBar.showEditIdentityDialog(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.brandBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.edit_rounded, size: 17),
                        label: const Text(
                          'Edit Profile & ID',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            QrConnectSheet.show(context, initialTab: 1),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.textPrimary,
                          side: const BorderSide(color: AppTheme.cardBorder),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.qr_code_2_rounded,
                            size: 18, color: Color(0xFF60A5FA)),
                        label: const Text(
                          'My QR Card',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Live Offline Activity Stats
          Row(
            children: [
              _StatCard(
                label: 'Files Shared',
                value: '$totalFiles',
                icon: Icons.folder_shared_rounded,
                color: const Color(0xFF38BDF8),
              ),
              const SizedBox(width: 10),
              _StatCard(
                label: 'Active Chats',
                value: '$totalChats',
                icon: Icons.chat_bubble_rounded,
                color: AppTheme.statusGreen,
              ),
              const SizedBox(width: 10),
              _StatCard(
                label: 'Pending Queue',
                value: '$pendingCount',
                icon: Icons.schedule_rounded,
                color: const Color(0xFFFBBF24),
              ),
            ],
          ),
          const SizedBox(height: 18),

          const Text(
            'Profile & Offline Preferences',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),

          Container(
            decoration: AppTheme.cardDecoration(radius: 18),
            child: Column(
              children: [
                SwitchListTile(
                  value: IdentityManager.autoReconnect,
                  activeThumbColor: AppTheme.brandBlue,
                  title: const Text(
                    'Auto-Radar & Queue Sync',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'Automatically flush pending messages when peers connect',
                    style: TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                  onChanged: (val) async {
                    await IdentityManager.setAutoReconnect(val);
                    setState(() {});
                  },
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),
                ListTile(
                  leading: const Icon(Icons.radar_rounded,
                      color: Color(0xFF60A5FA)),
                  title: const Text(
                    'Offline Hardware Status',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    _p2p.statusMessage,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: AppTheme.cardDecoration(radius: 16),
        child: Column(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}