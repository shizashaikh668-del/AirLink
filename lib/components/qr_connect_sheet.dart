import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/app_theme.dart';
import '../core/identity_manager.dart';
import '../services/offline/p2p_service.dart';

class QrConnectSheet extends StatefulWidget {
  final int initialTab; // 0 = Scan QR, 1 = My QR
  final ValueChanged<int>? onSwitchTab;

  const QrConnectSheet({
    super.key,
    this.initialTab = 0,
    this.onSwitchTab,
  });

  static Future<void> show(
    BuildContext context, {
    int initialTab = 0,
    ValueChanged<int>? onSwitchTab,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => QrConnectSheet(
        initialTab: initialTab,
        onSwitchTab: onSwitchTab,
      ),
    );
  }

  static void showConnectedActionPopup(
    BuildContext context, {
    required String peerName,
    ValueChanged<int>? onSwitchTab,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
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
            const SizedBox(height: 16),
            Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.statusGreenBg,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: AppTheme.statusGreen,
                size: 30,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              peerName,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Connected Offline • Choose an action',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.statusGreen,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      onSwitchTab?.call(1);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.brandBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                    label: const Text('Share'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      onSwitchTab?.call(3);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.surfaceElevated,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppTheme.cardBorder),
                      ),
                    ),
                    icon: const Icon(Icons.chat_bubble_rounded, size: 17),
                    label: const Text('Chats'),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await P2PService.instance.startVoiceCall();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.statusGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.call_rounded, size: 18),
                  label: const Text('Call'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  State<QrConnectSheet> createState() => _QrConnectSheetState();
}

class _QrConnectSheetState extends State<QrConnectSheet> {
  final P2PService _p2p = P2PService.instance;
  late int _tabIndex;
  bool _isProcessingScan = false;
  String? _scanFeedback;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab;
    _p2p.addListener(_onUpdate);
    if (_tabIndex == 1 && !_p2p.isHosting) {
      _p2p.startHosting();
    }
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _p2p.removeListener(_onUpdate);
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isProcessingScan) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null || raw.isEmpty) return;

    setState(() {
      _isProcessingScan = true;
      _scanFeedback = 'QR Detected! Connecting offline...';
    });

    final ok = await _p2p.connectWithQrPayload(raw);
    if (!mounted) return;

    if (ok) {
      final peer = _p2p.connectedPeerName ?? 'Offline Peer';
      final switchTab = widget.onSwitchTab;
      Navigator.pop(context);
      QrConnectSheet.showConnectedActionPopup(
        context,
        peerName: peer,
        onSwitchTab: switchTab,
      );
    } else {
      setState(() {
        _isProcessingScan = false;
        _scanFeedback = _p2p.statusMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).padding.bottom + 24,
      ),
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

          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppTheme.bgBlack,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _tabIndex = 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _tabIndex == 0
                            ? AppTheme.brandBlue
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Center(
                        child: Text(
                          'Scan Friend QR',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _tabIndex = 1);
                      if (!_p2p.isHosting) {
                        _p2p.startHosting();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _tabIndex == 1
                            ? AppTheme.brandBlue
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Center(
                        child: Text(
                          'My QR Code',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          if (_tabIndex == 0) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 250,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MobileScanner(
                      controller: MobileScannerController(
                        detectionSpeed: DetectionSpeed.noDuplicates,
                      ),
                      onDetect: _onDetect,
                    ),
                    Center(
                      child: Container(
                        width: 180,
                        height: 180,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppTheme.brandBlue,
                            width: 2.5,
                          ),
                        ),
                      ),
                    ),
                    if (_isProcessingScan)
                      Container(
                        color: Colors.black.withValues(alpha: 0.7),
                        child: const Center(
                          child: CircularProgressIndicator(
                            color: AppTheme.brandBlue,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _scanFeedback ?? 'Point camera at friend\'s AirLink QR to connect',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _scanFeedback != null
                    ? const Color(0xFF60A5FA)
                    : AppTheme.textSecondary,
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: QrImageView(
                data: _p2p.buildCurrentQrPayload(),
                version: QrVersions.auto,
                size: 205,
                eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: Color(0xFF0A0F18),
                ),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: Color(0xFF0D6EFD),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${IdentityManager.deviceName} • ${IdentityManager.airLinkId}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _p2p.isHosting
                  ? 'Hotspot Active • Ready for instant QR scan'
                  : _p2p.statusMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                color: _p2p.isHosting
                    ? AppTheme.statusGreen
                    : const Color(0xFFFBBF24),
              ),
            ),
          ],
        ],
      ),
    );
  }
}