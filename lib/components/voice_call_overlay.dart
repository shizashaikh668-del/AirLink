import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../services/offline/p2p_service.dart';

class VoiceCallOverlay extends StatefulWidget {
  final Widget child;
  const VoiceCallOverlay({super.key, required this.child});

  @override
  State<VoiceCallOverlay> createState() => _VoiceCallOverlayState();
}

class _VoiceCallOverlayState extends State<VoiceCallOverlay> {
  final P2PService _p2p = P2PService.instance;

  @override
  void initState() {
    super.initState();
    _p2p.addListener(_onUpdate);
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _p2p.removeListener(_onUpdate);
    super.dispose();
  }

  String _formatDuration(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final callState = _p2p.callState;

    return Stack(
      children: [
        widget.child,
        if (callState != OfflineCallState.idle)
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 14,
            right: 14,
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E1D33),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: callState == OfflineCallState.connected
                        ? AppTheme.statusGreen
                        : AppTheme.brandBlue,
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.65),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: callState == OfflineCallState.connected
                            ? AppTheme.statusGreenBg
                            : const Color(0x260D6EFD),
                      ),
                      child: Icon(
                        Icons.call_rounded,
                        color: callState == OfflineCallState.connected
                            ? AppTheme.statusGreen
                            : const Color(0xFF60A5FA),
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _p2p.callPeerName.isNotEmpty
                                ? _p2p.callPeerName
                                : 'Offline Peer',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            callState == OfflineCallState.incomingRinging
                                ? 'Incoming Offline Voice Call...'
                                : callState == OfflineCallState.outgoingRinging
                                    ? 'Ringing via Wi-Fi Direct...'
                                    : 'Live Offline Call • ${_formatDuration(_p2p.callSeconds)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: callState == OfflineCallState.connected
                                  ? AppTheme.statusGreen
                                  : const Color(0xFF93C5FD),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (callState == OfflineCallState.incomingRinging) ...[
                      IconButton(
                        onPressed: () => _p2p.acceptIncomingCall(),
                        style: IconButton.styleFrom(
                          backgroundColor: AppTheme.statusGreen,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.call_rounded, size: 19),
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (callState == OfflineCallState.connected) ...[
                      IconButton(
                        onPressed: () => _p2p.toggleMuteMic(),
                        style: IconButton.styleFrom(
                          backgroundColor: _p2p.isMicMuted
                              ? const Color(0xFFEF4444)
                              : AppTheme.surfaceElevated,
                          foregroundColor: Colors.white,
                        ),
                        icon: Icon(
                          _p2p.isMicMuted
                              ? Icons.mic_off_rounded
                              : Icons.mic_rounded,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    IconButton(
                      onPressed: () => _p2p.endVoiceCall(),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFEF4444),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.call_end_rounded, size: 19),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}