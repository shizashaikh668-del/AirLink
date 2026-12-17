import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../components/inline_media_browser.dart';
import 'chat_detail_page.dart';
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
    )
      ..addListener(_onRadarSweepTick)
      ..repeat();
    _p2p.addListener(_onP2pUpdate);
    HomePage.resetRadarSignal.addListener(_onResetRadarSignal);
    IdentityManager.version.addListener(_onP2pUpdate);
  }

  void _onResetRadarSignal() {
    if (mounted && _activeInlineCategory != null) {
      setState(() => _activeInlineCategory = null);
    }
  }

  double _lastSweepVal = 0.0;
  final Set<int> _pingedThisRotation = {};

  void _onRadarSweepTick() {
    final val = _radarSweepController.value;
    // Reset per-rotation trigger set when sweep completes a full 360Ãƒâ€šÃ‚Â° circle
    if (val < _lastSweepVal) {
      _pingedThisRotation.clear();
    }
    _lastSweepVal = val;

    if (_p2p.isConnected) {
      SonarPingService.resetEscalation();
      return;
    }

    final devs = _p2p.discoveredDevices;
    if (devs.isEmpty) return;

    // Angles where peer nodes sit on the radar dial (normalized 0.0..1.0 of full circle)
    const nodeTriggers = [0.62, 0.88, 0.14];
    final count = math.min(devs.length, nodeTriggers.length);
    for (int i = 0; i < count; i++) {
      final target = nodeTriggers[i];
      if (!_pingedThisRotation.contains(i) && (val - target).abs() < 0.035) {
        _pingedThisRotation.add(i);
        SonarPingService.onSweepHitDevice(devs[i].deviceAddress);
      }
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
              Builder(
                builder: (_) {
                  String dpPath = '';
                  final idMatch = RegExp(r'AIR-[A-Z0-9\-]+')
                      .firstMatch(device.deviceName);
                  if (idMatch != null) {
                    dpPath = _p2p.getPeerAvatarPath(idMatch.group(0)!) ?? '';
                  }
                  final hasDp = dpPath.isNotEmpty && File(dpPath).existsSync();
                  return CircleAvatar(
                    radius: 28,
                    backgroundColor: const Color(0x260D6EFD),
                    backgroundImage: hasDp ? FileImage(File(dpPath)) : null,
                    child: hasDp
                        ? null
                        : Text(
                            _initialsFor(device.deviceName),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF60A5FA),
                            ),
                          ),
                  );
                },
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
                'Signal Detected ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ ${device.deviceAddress}',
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
            tooltip: 'Host Group Room (2ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¦ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦ÃƒÂ¢Ã¢â€šÂ¬Ã…â€œ10)',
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
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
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

          // Rotating Sonar Radar Container (Exact Center Bindu Alignment)
          GestureDetector(
            onTap: () {
              if (!_p2p.isScanning && !_p2p.isHosting) {
                _p2p.prepareForTransfer(isReceiver: false);
              }
            },
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
              decoration: AppTheme.cardDecoration(radius: 20),
              child: Column(
                children: [
                  SizedBox(
                    height: 232,
                    width: double.infinity,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Rotating Radar Sweep + Concentric Rings
                        AnimatedBuilder(
                          animation: _radarSweepController,
                          builder: (context, _) {
                            return CustomPaint(
                              size: const Size(232, 232),
                              painter: _SonarRadarPainter(
                                sweepAngle:
                                    _radarSweepController.value * 2 * math.pi,
                                isScanning: _p2p.isScanning || _p2p.isHosting,
                              ),
                            );
                          },
                        ),

                        // Exact Center Bindu Radar Hub
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF0B1C34),
                            border: Border.all(
                              color: const Color(0xFF38BDF8),
                              width: 1.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF38BDF8)
                                    .withValues(alpha: 0.32),
                                blurRadius: 14,
                              ),
                            ],
                          ),
                          child: Center(
                            child: AppIcons.brandLogo(size: 38, borderRadius: 19),
                          ),
                        ),

                        // Floating Peer Signal Nodes around Sonar
                        if (devices.isNotEmpty)
                          Positioned(
                            top: 16,
                            left: 10,
                            child: _PeerRadarNode(
                              name: devices[0].deviceName,
                              initials: _initialsFor(devices[0].deviceName),
                              onTap: () => _showPeerConnectModal(devices[0]),
                            ),
                          ),
                        if (devices.length >= 2)
                          Positioned(
                            top: 24,
                            right: 10,
                            child: _PeerRadarNode(
                              name: devices[1].deviceName,
                              initials: _initialsFor(devices[1].deviceName),
                              onTap: () => _showPeerConnectModal(devices[1]),
                            ),
                          ),
                        if (devices.length >= 3)
                          Positioned(
                            bottom: 14,
                            right: 14,
                            child: _PeerRadarNode(
                              name: devices[2].deviceName,
                              initials: _initialsFor(devices[2].deviceName),
                              onTap: () => _showPeerConnectModal(devices[2]),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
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
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0x1F0D6EFD),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.brandBlue.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'Visible as: ${IdentityManager.deviceName} (${IdentityManager.airLinkId}) ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¢ ${IdentityManager.bioStatus}',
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
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () => QrConnectSheet.show(
                      context,
                      initialTab: 0,
                      onSwitchTab: widget.onSwitchTab,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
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

          // Unseen Incoming Messages Only (Hidden when all messages are seen or empty)
          if (_p2p.unseenIncomingThreads.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text(
                      'Unread Offline Messages',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.statusGreenBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${_p2p.unseenIncomingThreads.length} New',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.statusGreen,
                        ),
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () => widget.onSwitchTab(3),
                  child: const Text(
                    'All Chats',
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
            ..._p2p.unseenIncomingThreads.take(3).map((thread) {
              final previewText =
                  thread.lastMessage.startsWith('::AIRLINK_FILE::')
                      ? 'Sent a project / HTML file'
                      : thread.lastMessage;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GestureDetector(
                  onTap: () async {
                    await _p2p.markPeerChatAsSeen(thread.peerId);
                    if (!context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatDetailPage(
                          peerId: thread.peerId,
                          peerName: thread.peerName,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceDark,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppTheme.statusGreen.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        Builder(
                          builder: (_) {
                            final dpPath =
                                _p2p.getPeerAvatarPath(thread.peerId) ?? '';
                            final hasDp =
                                dpPath.isNotEmpty && File(dpPath).existsSync();
                            return CircleAvatar(
                              radius: 20,
                              backgroundColor: const Color(0x1F22C55E),
                              backgroundImage:
                                  hasDp ? FileImage(File(dpPath)) : null,
                              child: hasDp
                                  ? null
                                  : Text(
                                      _initialsFor(thread.peerName),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.statusGreen,
                                      ),
                                    ),
                            );
                          },
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                thread.peerName,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                previewText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 9,
                          height: 9,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.statusGreen,
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            color: AppTheme.textMuted),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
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
      final sweepRect = Rect.fromCircle(center: center, radius: (size.width / 2) - 4);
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
      canvas.drawCircle(center, (size.width / 2) - 4, sweepPaint);
    }

    // Concentric rings
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final maxR = (size.width / 2) - 4;
    final radii = [maxR * 0.42, maxR * 0.71, maxR];
    final alphas = [0.30, 0.22, 0.15];

    for (int i = 0; i < radii.length; i++) {
      ringPaint.color = const Color(0xFF38BDF8).withValues(alpha: alphas[i]);
      canvas.drawCircle(center, radii[i], ringPaint);
    }

    // Subtle crosshair lines intersecting at exact center bindu
    final crossPaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.10)
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(center.dx - maxR, center.dy), Offset(center.dx + maxR, center.dy), crossPaint);
    canvas.drawLine(Offset(center.dx, center.dy - maxR), Offset(center.dx, center.dy + maxR), crossPaint);
  }

  @override
  bool shouldRepaint(covariant _SonarRadarPainter oldDelegate) =>
      oldDelegate.sweepAngle != sweepAngle ||
      oldDelegate.isScanning != isScanning;
}