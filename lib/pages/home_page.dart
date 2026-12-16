import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../components/inline_media_browser.dart';
import 'package:flutter_p2p_connection/flutter_p2p_connection.dart';
import '../components/airlink_top_bar.dart';
import '../components/qr_connect_sheet.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';
import '../core/identity_manager.dart';
import '../services/offline/p2p_service.dart';
import '../services/offline/sonar_ping_service.dart';

class HomePage extends StatefulWidget {
  final ValueChanged<int> onSwitchTab;

  static final ValueNotifier<int> resetRadarSignal = ValueNotifier<int>(0);

  static void jumpToRadar() {
    resetRadarSignal.value++;
  }

  const HomePage({super.key, required this.onSwitchTab});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  final P2PService _p2p = P2PService.instance;
  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _radarSweepController;
  String _searchQuery = '';
  String? _activeInlineCategory;

  @override
  void initState() {
    super.initState();
    _radarSweepController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
    _p2p.addListener(_onP2pUpdate);
    HomePage.resetRadarSignal.addListener(_onResetRadarSignal);
    IdentityManager.version.addListener(_onP2pUpdate);
  }

  void _onResetRadarSignal() {
    if (mounted && _activeInlineCategory != null) {
      setState(() => _activeInlineCategory = null);
    }
  }

  void _onP2pUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _radarSweepController.dispose();
    _p2p.removeListener(_onP2pUpdate);
    HomePage.resetRadarSignal.removeListener(_onResetRadarSignal);
    IdentityManager.version.removeListener(_onP2pUpdate);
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

  void _showPeerConnectModal(BleDiscoveredDevice device) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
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
              const SizedBox(height: 18),
              CircleAvatar(
                radius: 28,
                backgroundColor: const Color(0x260D6EFD),
                child: Text(
                  _initialsFor(device.deviceName),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF60A5FA),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                device.deviceName,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Signal Detected ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¢ ${device.deviceAddress}',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.statusGreen,
                ),
              ),
              const SizedBox(height: 20),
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
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: AppIcons.svg(AppIcons.radarPulse, size: 18),
                  label: const Text(
                    'Connect Offline Now',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final devices = _p2p.discoveredDevices.where((d) {
      if (_searchQuery.isEmpty) return true;
      return d.deviceName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          d.deviceAddress.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    final categories = [
      (icon: AppIcons.gallery, label: 'Gallery'),
      (icon: AppIcons.music, label: 'Music'),
      (icon: AppIcons.docs, label: 'Docs'),
      (icon: AppIcons.apps, label: 'Apps'),
    ];

    return Scaffold(
      appBar: AirLinkTopBar(
        actions: [
          IconButton(
            onPressed: () => QrConnectSheet.show(
              context,
              initialTab: 0,
              onSwitchTab: widget.onSwitchTab,
            ),
            icon: AppIcons.svg(AppIcons.qrScan, size: 20),
            tooltip: 'Scan QR Code',
          ),
          IconButton(
            onPressed: () async {
              if (_p2p.isHosting) {
                await _p2p.stopHosting();
              } else {
                await _p2p.prepareForTransfer(isReceiver: true);
              }
            },
            icon: AppIcons.svg(
              AppIcons.groupAdd,
              size: 20,
              color: _p2p.isHosting ? AppTheme.statusGreen : Colors.white,
            ),
            tooltip: 'Host Group Room (2ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â€šÂ¬Ã…â€œ10)',
          ),
        ],
      ),
      body: _activeInlineCategory != null
          ? InlineMediaBrowser(
              initialCategory: _activeInlineCategory!,
              onCloseToRadar: () => setState(() => _activeInlineCategory = null),
              onSwitchTab: widget.onSwitchTab,
            )
          : ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          // Dual Cyber Glass Action Cards: Send Files | Receive / Host
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () async {
                    final ready = await _p2p.prepareForTransfer(isReceiver: false);
                    if (!context.mounted) return;
                    if (ready) {
                      widget.onSwitchTab(1);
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
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 14, horizontal: 14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0x330D6EFD), Color(0x140D6EFD)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppTheme.brandBlue.withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.upload_rounded,
                            color: Color(0xFF60A5FA), size: 22),
                        SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Send Files',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'Auto-Radar',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () async {
                    if (_p2p.isHosting) {
                      QrConnectSheet.show(
                        context,
                        initialTab: 1,
                        onSwitchTab: widget.onSwitchTab,
                      );
                      return;
                    }
                    final ready =
                        await _p2p.prepareForTransfer(isReceiver: true);
                    if (!context.mounted) return;
                    if (ready) {
                      QrConnectSheet.show(
                        context,
                        initialTab: 1,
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
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 14, horizontal: 14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _p2p.isHosting
                            ? [
                                const Color(0x3322C55E),
                                const Color(0x1422C55E),
                              ]
                            : [
                                const Color(0x2606B6D4),
                                const Color(0x1006B6D4),
                              ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _p2p.isHosting
                            ? AppTheme.statusGreen
                            : const Color(0xFF22D3EE).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.wifi_tethering_rounded,
                          color: _p2p.isHosting
                              ? AppTheme.statusGreen
                              : const Color(0xFF22D3EE),
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _p2p.isHosting
                                    ? 'Receiving...'
                                    : 'Receive / Host',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const Text(
                                'QR + Hotspot',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Search Bar
          Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: AppTheme.cardDecoration(radius: 12),
            child: Row(
              children: [
                AppIcons.svg(AppIcons.search,
                    size: 16, color: AppTheme.textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textPrimary,
                    ),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: 'Search nearby device or AirLink ID...',
                      hintStyle: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Sonar Radar Header with Signal Count + "Tit" Ping Sound Toggle
          Row(
            children: [
              const Text(
                'Sonar Signal Radar',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () async {
                  setState(() {
                    SonarPingService.isSoundEnabled =
                        !SonarPingService.isSoundEnabled;
                  });
                  if (SonarPingService.isSoundEnabled) {
                    await SonarPingService.playRadarPing();
                  }
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        SonarPingService.isSoundEnabled
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        size: 13,
                        color: SonarPingService.isSoundEnabled
                            ? const Color(0xFF38BDF8)
                            : AppTheme.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        SonarPingService.isSoundEnabled ? 'Ping ON' : 'Muted',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: SonarPingService.isSoundEnabled
                              ? const Color(0xFF38BDF8)
                              : AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.statusGreenBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _p2p.isConnected
                      ? 'Connected'
                      : '${devices.length} Signal${devices.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.statusGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Rotating Sonar Radar Container
          GestureDetector(
            onTap: () {
              if (!_p2p.isScanning && !_p2p.isHosting) {
                _p2p.prepareForTransfer(isReceiver: false);
              }
            },
            child: Container(
              height: 290,
              decoration: AppTheme.cardDecoration(radius: 20),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Rotating Radar Sweep + Concentric Rings
                  AnimatedBuilder(
                    animation: _radarSweepController,
                    builder: (context, _) {
                      return CustomPaint(
                        size: const Size(290, 290),
                        painter: _SonarRadarPainter(
                          sweepAngle:
                              _radarSweepController.value * 2 * math.pi,
                          isScanning: _p2p.isScanning || _p2p.isHosting,
                        ),
                      );
                    },
                  ),

                  // Center Radar Hub Button
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0x2E0D6EFD),
                          border: Border.all(
                            color: AppTheme.brandBlue.withValues(alpha: 0.7),
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: AppIcons.svg(
                            AppIcons.radarPulse,
                            size: 26,
                            color: const Color(0xFF38BDF8),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _p2p.statusMessage,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            GestureDetector(
                              onTap: () => AirLinkTopBar.showEditIdentityDialog(context),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0x1F0D6EFD),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppTheme.brandBlue.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Text(
                                  'Visible as: ${IdentityManager.deviceName} (${IdentityManager.airLinkId}) • ${IdentityManager.bioStatus}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF60A5FA),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // Floating Peer Signal Nodes around Sonar
                  if (devices.isNotEmpty)
                    Positioned(
                      top: 24,
                      left: 18,
                      child: _PeerRadarNode(
                        name: devices[0].deviceName,
                        initials: _initialsFor(devices[0].deviceName),
                        onTap: () => _showPeerConnectModal(devices[0]),
                      ),
                    ),
                  if (devices.length >= 2)
                    Positioned(
                      top: 34,
                      right: 18,
                      child: _PeerRadarNode(
                        name: devices[1].deviceName,
                        initials: _initialsFor(devices[1].deviceName),
                        onTap: () => _showPeerConnectModal(devices[1]),
                      ),
                    ),
                  if (devices.length >= 3)
                    Positioned(
                      bottom: 42,
                      right: 22,
                      child: _PeerRadarNode(
                        name: devices[2].deviceName,
                        initials: _initialsFor(devices[2].deviceName),
                        onTap: () => _showPeerConnectModal(devices[2]),
                      ),
                    ),

                  // Bottom QR Quick Connect Pill
                  Positioned(
                    bottom: 12,
                    child: GestureDetector(
                      onTap: () => QrConnectSheet.show(
                        context,
                        initialTab: 0,
                        onSwitchTab: widget.onSwitchTab,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIcons.svg(
                              AppIcons.qrScan,
                              size: 14,
                              color: const Color(0xFF60A5FA),
                            ),
                            const SizedBox(width: 7),
                            const Text(
                              'Scan QR to Connect',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Quick Category Chips
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: categories.map((cat) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _activeInlineCategory = cat.label;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 9, horizontal: 4),
                      decoration: AppTheme.cardDecoration(radius: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AppIcons.svg(cat.icon, size: 13),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              cat.label,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Live Recent Offline Chats Preview
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recent Offline Chats',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              GestureDetector(
                onTap: () => widget.onSwitchTab(3),
                child: const Text(
                  'Open Chats',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF60A5FA),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_p2p.chatThreads.isNotEmpty)
            GestureDetector(
              onTap: () => widget.onSwitchTab(3),
              child: Container(
                padding: const EdgeInsets.all(13),
                decoration: AppTheme.cardDecoration(radius: 16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: const Color(0x1F22C55E),
                      child: Text(
                        _initialsFor(_p2p.chatThreads.first.peerName),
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
                            _p2p.chatThreads.first.peerName,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _p2p.chatThreads.first.lastMessage,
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
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: AppTheme.cardDecoration(radius: 16),
              child: const Row(
                children: [
                  Icon(Icons.radar_rounded,
                      color: Color(0xFF38BDF8), size: 22),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Sonar scanning nearby phones automatically ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â you will hear a "tit" ping when a signal is detected.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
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

class _PeerRadarNode extends StatelessWidget {
  final String name;
  final String initials;
  final VoidCallback onTap;

  const _PeerRadarNode({
    required this.name,
    required this.initials,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF10243E),
                      border: Border.all(
                        color: const Color(0xFF38BDF8),
                        width: 2,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        initials,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 1,
                    bottom: 1,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.statusGreen,
                        border: Border.all(color: AppTheme.bgBlack, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: const Text(
                  'Tap to Connect',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            name,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SonarRadarPainter extends CustomPainter {
  final double sweepAngle;
  final bool isScanning;

  _SonarRadarPainter({
    required this.sweepAngle,
    required this.isScanning,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Rotating cyan sonar beam wedge
    if (isScanning) {
      final sweepRect = Rect.fromCircle(center: center, radius: 132);
      final sweepPaint = Paint()
        ..shader = SweepGradient(
          startAngle: 0.0,
          endAngle: math.pi / 2.2,
          colors: [
            const Color(0xFF06B6D4).withValues(alpha: 0.0),
            const Color(0xFF06B6D4).withValues(alpha: 0.24),
          ],
          transform: GradientRotation(sweepAngle),
        ).createShader(sweepRect);
      canvas.drawCircle(center, 132, sweepPaint);
    }

    // Concentric rings
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final radii = [52.0, 92.0, 132.0];
    final alphas = [0.28, 0.20, 0.14];

    for (int i = 0; i < radii.length; i++) {
      ringPaint.color = const Color(0xFF38BDF8).withValues(alpha: alphas[i]);
      canvas.drawCircle(center, radii[i], ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SonarRadarPainter oldDelegate) =>
      oldDelegate.sweepAngle != sweepAngle ||
      oldDelegate.isScanning != isScanning;
}