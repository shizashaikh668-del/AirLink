import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../components/airlink_top_bar.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';

class _NearbyPeer {
  final String name;
  final String airId;
  final String initials;
  final Color ringColor;
  final Alignment alignment;
  final bool isSelected;

  const _NearbyPeer({
    required this.name,
    required this.airId,
    required this.initials,
    required this.ringColor,
    required this.alignment,
    this.isSelected = false,
  });
}

class HomePage extends StatefulWidget {
  final ValueChanged<int> onSwitchTab;

  const HomePage({super.key, required this.onSwitchTab});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  late final AnimationController _radarController;
  final TextEditingController _searchController = TextEditingController();
  int _selectedPeerIndex = 2;

  final List<_NearbyPeer> _peers = const [
    _NearbyPeer(
      name: 'Sajid',
      airId: 'AIR-4019-B3X',
      initials: 'SJ',
      ringColor: Color(0xFF22C55E),
      alignment: Alignment(-0.62, -0.56),
    ),
    _NearbyPeer(
      name: 'Mahi',
      airId: 'AIR-7215-W8K',
      initials: 'MH',
      ringColor: Color(0xFF38BDF8),
      alignment: Alignment(0.68, -0.24),
    ),
    _NearbyPeer(
      name: 'Vikram',
      airId: 'AIR-9354-K1M',
      initials: 'VK',
      ringColor: Color(0xFF0D6EFD),
      alignment: Alignment(-0.22, 0.56),
      isSelected: true,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _radarController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _showPeerActions(_NearbyPeer peer) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.cardBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '${peer.name} ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¢ ${peer.airId}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Offline Wi-Fi Direct Peer ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¢ Ready',
              style: TextStyle(fontSize: 12, color: AppTheme.statusGreen),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      widget.onSwitchTab(1);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.brandBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                    label: const Text('Send Files'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      widget.onSwitchTab(3);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: AppTheme.cardBorder),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                    label: const Text('Chat'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Starting offline voice call with ${peer.name}...'),
                        backgroundColor: AppTheme.surfaceElevated,
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.statusGreen,
                    side: const BorderSide(color: AppTheme.cardBorder),
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Icon(Icons.call_rounded, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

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
            onPressed: () => widget.onSwitchTab(1),
            icon: AppIcons.svg(AppIcons.qrScan, size: 20),
            tooltip: 'Scan QR',
          ),
          IconButton(
            onPressed: () => widget.onSwitchTab(1),
            icon: AppIcons.svg(AppIcons.groupAdd, size: 20),
            tooltip: 'Group Room',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          // Top Quick Action Pills (Scan QR to Connect | Group Room 2-10)
          Row(
            children: [
              Expanded(
                child: _TopActionPill(
                  icon: Icons.qr_code_scanner_rounded,
                  label: 'Scan QR to Connect',
                  onTap: () => widget.onSwitchTab(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TopActionPill(
                  icon: Icons.groups_rounded,
                  label: 'Group Room (2ÃƒÂ¢Ã¢â€šÂ¬Ã¢â‚¬Å“10)',
                  onTap: () => widget.onSwitchTab(1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Search AirLink ID Field
          Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: AppTheme.cardDecoration(radius: 12),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, size: 18, color: AppTheme.textMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    style: const TextStyle(fontSize: 12.5, color: AppTheme.textPrimary),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: 'Search AirLink ID (e.g. AIR-8492-X7K)...',
                      hintStyle: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Nearby Devices Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Nearby Devices',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.statusGreenBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  '3 Online',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.statusGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Concentric Circular Radar Scanner Container
          Container(
            height: 290,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const RadialGradient(
                center: Alignment.center,
                radius: 0.95,
                colors: [
                  Color(0xFF0E1D33),
                  Color(0xFF080D14),
                  AppTheme.bgBlack,
                ],
              ),
              border: Border.all(color: AppTheme.cardBorder, width: 1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                children: [
                  // Animated Concentric Radar Rings + Sweep
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _radarController,
                      builder: (context, _) {
                        return CustomPaint(
                          painter: _RadarPainter(progress: _radarController.value),
                        );
                      },
                    ),
                  ),

                  // Center Signal Node
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF10243E),
                            border: Border.all(
                              color: AppTheme.brandBlue.withValues(alpha: 0.6),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.brandBlue.withValues(alpha: 0.35),
                                blurRadius: 18,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.sensors_rounded,
                            color: Color(0xFF60A5FA),
                            size: 22,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Scanning nearby devices...',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const Text(
                          '0.0 MB/s',
                          style: TextStyle(
                            fontSize: 9.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Nearby Peer Avatars Positioned on Radar Rings
                  ...List.generate(_peers.length, (index) {
                    final peer = _peers[index];
                    final selected = _selectedPeerIndex == index;
                    return Align(
                      alignment: peer.alignment,
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _selectedPeerIndex = index);
                          _showPeerActions(peer);
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: AppTheme.surfaceElevated,
                                        border: Border.all(
                                          color: selected
                                              ? AppTheme.brandBlue
                                              : peer.ringColor,
                                          width: 2,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: peer.ringColor.withValues(alpha: 0.3),
                                            blurRadius: 10,
                                          ),
                                        ],
                                      ),
                                      child: Center(
                                        child: Text(
                                          peer.initials,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      right: -1,
                                      bottom: -1,
                                      child: Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: AppTheme.statusGreen,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: AppTheme.bgBlack,
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (selected) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surfaceElevated.withValues(alpha: 0.95),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: AppTheme.cardBorder),
                                    ),
                                    child: const Text(
                                      'Connect ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¢ Chat ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¢ Call',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${peer.name} ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¢ ${peer.airId}',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Quick Share Categories
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: categories.map((cat) {
              final color = cat['color'] as Color;
              return GestureDetector(
                onTap: () => widget.onSwitchTab(1),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: AppTheme.cardDecoration(radius: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcons.svg(cat['icon'] as String, size: 15, color: color),
                      const SizedBox(width: 5),
                      Text(
                        cat['label'] as String,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),

          // Recent Offline Chats Section
          const Text(
            'Recent Offline Chats',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: AppTheme.cardDecoration(radius: 16),
            child: const Row(
              children: [
                const CircleAvatar(radius: 20, backgroundColor: Color(0x1F0D6EFD), child: Text(
                    'SJ',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.brandBlue,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sajid (AIR-4019-B3X)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Tap a radar peer to share files or chat offline',
                        style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppTheme.textMuted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _TopActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: AppTheme.cardDecoration(radius: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: const Color(0xFF60A5FA)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final double progress;

  _RadarPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.min(size.width, size.height) * 0.48;

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // 4 Static Concentric Radar Rings
    for (int i = 1; i <= 4; i++) {
      final radius = maxRadius * (i / 4);
      ringPaint.color = const Color(0xFF38BDF8).withValues(alpha: 0.14 - (i * 0.02));
      canvas.drawCircle(center, radius, ringPaint);
    }

    // Expanding Pulse Ring
    final pulseRadius = maxRadius * progress;
    final pulsePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = const Color(0xFF0D6EFD).withValues(alpha: (1.0 - progress) * 0.45);
    canvas.drawCircle(center, pulseRadius, pulsePaint);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
