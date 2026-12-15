import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_p2p_connection/flutter_p2p_connection.dart';
import '../components/airlink_top_bar.dart';
import '../components/qr_connect_sheet.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';
import '../services/offline/p2p_service.dart';

class HomePage extends StatefulWidget {
  final ValueChanged<int> onSwitchTab;

  const HomePage({super.key, required this.onSwitchTab});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  late final AnimationController _radarController;
  final TextEditingController _searchController = TextEditingController();
  final P2PService _p2p = P2PService.instance;
  int _selectedPeerIndex = 0;
  String _searchQuery = '';

  static const List<Alignment> _radarSlots = [
    Alignment(-0.62, -0.54),
    Alignment(0.66, -0.26),
    Alignment(-0.24, 0.56),
    Alignment(0.56, 0.48),
    Alignment(-0.68, 0.16),
    Alignment(0.14, -0.64),
  ];

  static const List<Color> _ringPalette = [
    Color(0xFF22C55E),
    Color(0xFF38BDF8),
    Color(0xFF0D6EFD),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
  ];

  @override
  void initState() {
    super.initState();
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();

    _p2p.addListener(_onP2pChanged);
    _p2p.initAndStartRadar();
  }

  void _onP2pChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _p2p.removeListener(_onP2pChanged);
    _radarController.dispose();
    _searchController.dispose();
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

  void _showPeerActions(BleDiscoveredDevice device) {
    final alreadyConnected =
        _p2p.isConnected && _p2p.connectedPeerAddress == device.deviceAddress;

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
              device.deviceName,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              alreadyConnected
                  ? 'Connected via Wi-Fi Direct'
                  : 'MAC: ${device.deviceAddress} ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¢ Tap Connect to pair',
              style: TextStyle(
                fontSize: 12,
                color: alreadyConnected
                    ? AppTheme.statusGreen
                    : AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            if (!alreadyConnected)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    final ok = await _p2p.connectToDevice(device);
                    if (!mounted) return;
                    if (ok) {
                      QrConnectSheet.showConnectedActionPopup(
                        context,
                        peerName: device.deviceName,
                        onSwitchTab: widget.onSwitchTab,
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            _p2p.statusMessage,
                            style: const TextStyle(color: Colors.white),
                          ),
                          backgroundColor: const Color(0xFF1E293B),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.brandBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.wifi_tethering_rounded, size: 18),
                  label: const Text('Connect Offline (Wi-Fi Direct)'),
                ),
              )
            else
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
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _p2p.disconnectAll();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFEF4444),
                      side: const BorderSide(color: AppTheme.cardBorder),
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Icon(Icons.link_off_rounded, size: 18),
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

    final allDevices = _p2p.discoveredDevices;
    final filteredDevices = _searchQuery.isEmpty
        ? allDevices
        : allDevices
            .where((d) =>
                d.deviceName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                d.deviceAddress.toLowerCase().contains(_searchQuery.toLowerCase()))
            .toList();

    final onlineCount = _p2p.isConnected
        ? math.max(1, _p2p.groupClients.length)
        : filteredDevices.length;

    return Scaffold(
      appBar: AirLinkTopBar(
        actions: [
          IconButton(
            onPressed: () => QrConnectSheet.show(context, initialTab: 0, onSwitchTab: widget.onSwitchTab),
            icon: AppIcons.svg(AppIcons.qrScan, size: 20),
            tooltip: 'Scan QR',
          ),
          IconButton(
            onPressed: () {
              if (_p2p.isHosting) {
                _p2p.stopHosting();
              } else {
                _p2p.startHosting();
              }
            },
            icon: Icon(
              _p2p.isHosting ? Icons.wifi_tethering_off_rounded : Icons.wifi_tethering_rounded,
              color: _p2p.isHosting ? AppTheme.statusGreen : Colors.white,
              size: 21,
            ),
            tooltip: _p2p.isHosting ? 'Stop Hosting' : 'Receive / Host Mode',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          // Top Quick Action Pills (Receive / Host Mode | Scan Nearby)
          Row(
            children: [
              Expanded(
                child: _TopActionPill(
                  icon: _p2p.isHosting
                      ? Icons.sensors_off_rounded
                      : Icons.wifi_tethering_rounded,
                  label: _p2p.isHosting ? 'Hosting ON (Stop)' : 'Receive / Host',
                  isActive: _p2p.isHosting,
                  onTap: () {
                    if (_p2p.isHosting) {
                      _p2p.stopHosting();
                    } else {
                      _p2p.startHosting();
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TopActionPill(
                  icon: Icons.radar_rounded,
                  label: _p2p.isScanning ? 'Scanning...' : 'Scan Nearby',
                  isActive: _p2p.isScanning,
                  onTap: () async {
                      final ready = await _p2p.prepareForTransfer(isReceiver: false);
                      if (!ready && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              _p2p.statusMessage,
                              style: const TextStyle(color: Colors.white),
                            ),
                            backgroundColor: const Color(0xFF1E293B),
                          ),
                        );
                      }
                    },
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
                    onChanged: (val) => setState(() => _searchQuery = val.trim()),
                    style: const TextStyle(fontSize: 12.5, color: AppTheme.textPrimary),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: 'Search nearby device or AirLink ID...',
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
                  color: onlineCount > 0
                      ? AppTheme.statusGreenBg
                      : AppTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _p2p.isConnected
                      ? 'Connected'
                      : '$onlineCount Online',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: onlineCount > 0
                        ? AppTheme.statusGreen
                        : AppTheme.textSecondary,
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
                  // Animated Concentric Radar Rings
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

                  // Center Signal Node (Tap to rescan)
                  Center(
                    child: GestureDetector(
                      onTap: () async {
                      final ready = await _p2p.prepareForTransfer(isReceiver: false);
                      if (!ready && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              _p2p.statusMessage,
                              style: const TextStyle(color: Colors.white),
                            ),
                            backgroundColor: const Color(0xFF1E293B),
                          ),
                        );
                      }
                    },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF10243E),
                              border: Border.all(
                                color: (_p2p.isConnected
                                        ? AppTheme.statusGreen
                                        : AppTheme.brandBlue)
                                    .withValues(alpha: 0.7),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (_p2p.isConnected
                                          ? AppTheme.statusGreen
                                          : AppTheme.brandBlue)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 18,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: Icon(
                              _p2p.isHosting
                                  ? Icons.wifi_tethering_rounded
                                  : Icons.sensors_rounded,
                              color: _p2p.isConnected
                                  ? AppTheme.statusGreen
                                  : const Color(0xFF60A5FA),
                              size: 22,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              _p2p.statusMessage,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                          Text(
                            _p2p.isConnected ? 'Wi-Fi Direct Active' : 'Tap to rescan',
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Real Discovered Peer Avatars on Radar Rings
                  ...List.generate(
                    math.min(filteredDevices.length, _radarSlots.length),
                    (index) {
                      final device = filteredDevices[index];
                      final selected = _selectedPeerIndex == index;
                      final ringColor = _ringPalette[index % _ringPalette.length];
                      final alignment = _radarSlots[index];

                      return Align(
                        alignment: alignment,
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _selectedPeerIndex = index);
                            _showPeerActions(device);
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
                                                : ringColor,
                                            width: 2,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: ringColor.withValues(alpha: 0.3),
                                              blurRadius: 10,
                                            ),
                                          ],
                                        ),
                                        child: Center(
                                          child: Text(
                                            _initialsFor(device.deviceName),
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
                                        color: AppTheme.surfaceElevated
                                            .withValues(alpha: 0.95),
                                        borderRadius: BorderRadius.circular(14),
                                        border:
                                            Border.all(color: AppTheme.cardBorder),
                                      ),
                                      child: const Text(
                                        'Tap to Connect',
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
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  device.deviceName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
                    },
                  ),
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

          // Live Recent Offline Chat Card
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recent Offline Chats',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              GestureDetector(
                onTap: () => widget.onSwitchTab(3),
                child: const Text(
                  'Open Chat',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF60A5FA),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_p2p.chatMessages.isNotEmpty)
            GestureDetector(
              onTap: () => widget.onSwitchTab(3),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: AppTheme.cardDecoration(radius: 16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: const Color(0x1F22C55E),
                      child: Text(
                        _initialsFor(_p2p.chatMessages.last.senderName),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.statusGreen,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _p2p.chatMessages.last.isMe
                                ? 'You'
                                : _p2p.chatMessages.last.senderName,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _p2p.chatMessages.last.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded,
                        color: AppTheme.textMuted),
                  ],
                ),
              ),
            ),

          // Active P2P Connection / Guide Card
          const Text(
            'Offline Radar Status',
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
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0x1F0D6EFD),
                  child: Icon(
                    _p2p.isConnected
                        ? Icons.check_circle_rounded
                        : Icons.wifi_tethering_rounded,
                    size: 20,
                    color: _p2p.isConnected
                        ? AppTheme.statusGreen
                        : AppTheme.brandBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _p2p.isConnected
                            ? 'Connected: ${_p2p.connectedPeerName ?? "Peer"}'
                            : (_p2p.isHosting
                                ? 'Hosting Wi-Fi Direct Group'
                                : 'How to Connect Two Phones'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _p2p.isConnected
                            ? 'Ready to send files & chat offline'
                            : 'Tap "Receive / Host" on Phone A, and "Scan Nearby" on Phone B.',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_p2p.isConnected)
                  IconButton(
                    onPressed: () => _p2p.disconnectAll(),
                    icon: const Icon(Icons.link_off_rounded, color: Color(0xFFEF4444)),
                    tooltip: 'Disconnect',
                  ),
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
  final bool isActive;
  final VoidCallback onTap;

  const _TopActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF10243E) : AppTheme.surfaceDark,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive ? AppTheme.brandBlue : AppTheme.cardBorder,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isActive ? AppTheme.statusGreen : const Color(0xFF60A5FA),
            ),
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

    for (int i = 1; i <= 4; i++) {
      final radius = maxRadius * (i / 4);
      ringPaint.color = const Color(0xFF38BDF8).withValues(alpha: 0.14 - (i * 0.02));
      canvas.drawCircle(center, radius, ringPaint);
    }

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