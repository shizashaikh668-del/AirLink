import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../services/offline/p2p_service.dart';

class ChatDetailPage extends StatefulWidget {
  final String peerId;
  final String peerName;

  const ChatDetailPage({
    super.key,
    required this.peerId,
    required this.peerName,
  });

  @override
  State<ChatDetailPage> createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends State<ChatDetailPage> {
  final P2PService _p2p = P2PService.instance;
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _p2p.registerChatPeer(widget.peerId, peerName: widget.peerName);
    _p2p.addListener(_onUpdate);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  void _onUpdate() {
    if (!mounted) return;
    setState(() {});
    _scrollToBottom();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _p2p.removeListener(_onUpdate);
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    _msgController.clear();

    final sentNow = await _p2p.sendChatMessageToPeer(
      peerId: widget.peerId,
      peerName: widget.peerName,
      text: text,
    );

    if (!sentNow && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Message queued as Pending — will auto-send when device connects nearby!',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Color(0xFF1E293B),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final messages = _p2p.messagesForPeer(widget.peerId);
    final isPeerOnline = _p2p.isConnected &&
        ((_p2p.connectedPeerName ?? '')
                .toLowerCase()
                .contains(widget.peerId.toLowerCase()) ||
            (_p2p.connectedPeerName ?? '')
                .toLowerCase()
                .contains(widget.peerName.toLowerCase()));

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceDark,
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0x260D6EFD),
              child: Text(
                widget.peerName.isNotEmpty
                    ? widget.peerName[0].toUpperCase()
                    : 'A',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF60A5FA),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.peerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    isPeerOnline
                        ? 'Connected Offline • ${widget.peerId}'
                        : 'ID: ${widget.peerId} • Offline Queue Ready',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: isPeerOnline
                          ? AppTheme.statusGreen
                          : AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () async {
              if (!_p2p.isConnected) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Connect nearby first to start offline voice call',
                      style: TextStyle(color: Colors.white),
                    ),
                    backgroundColor: Color(0xFF1E293B),
                  ),
                );
                return;
              }
              await _p2p.startVoiceCall();
            },
            icon: const Icon(Icons.call_rounded,
                color: AppTheme.statusGreen, size: 21),
            tooltip: 'Offline Voice Call',
          ),
          if (messages.isNotEmpty)
            IconButton(
              onPressed: () => _p2p.clearPeerChat(widget.peerId),
              icon: const Icon(Icons.delete_outline_rounded, size: 20),
              tooltip: 'Clear Chat',
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_clock_rounded,
                              size: 40, color: AppTheme.textMuted),
                          const SizedBox(height: 10),
                          Text(
                            'Chat with ${widget.peerName} (${widget.peerId})',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Send a message anytime — if disconnected, it stays Pending and auto-sends when nearby!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[index];
                      final isPending = msg.isMe && msg.status == 'pending';

                      return Align(
                        alignment: msg.isMe
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.78,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: msg.isMe
                                ? (isPending
                                    ? const Color(0xFF1D4ED8)
                                    : AppTheme.brandBlue)
                                : AppTheme.surfaceElevated,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(msg.isMe ? 16 : 4),
                              bottomRight: Radius.circular(msg.isMe ? 4 : 16),
                            ),
                            border: msg.isMe
                                ? null
                                : Border.all(color: AppTheme.cardBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                msg.text,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _formatTime(msg.timestamp),
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: msg.isMe
                                          ? Colors.white.withValues(alpha: 0.78)
                                          : AppTheme.textMuted,
                                    ),
                                  ),
                                  if (msg.isMe) ...[
                                    const SizedBox(width: 5),
                                    Icon(
                                      isPending
                                          ? Icons.schedule_rounded
                                          : Icons.done_all_rounded,
                                      size: 13,
                                      color: isPending
                                          ? const Color(0xFFFBBF24)
                                          : Colors.white,
                                    ),
                                    if (isPending) ...[
                                      const SizedBox(width: 3),
                                      const Text(
                                        'Pending',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFFBBF24),
                                        ),
                                      ),
                                    ],
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Message Input Bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: const BoxDecoration(
                color: AppTheme.surfaceDark,
                border: Border(
                  top: BorderSide(color: AppTheme.cardBorder, width: 1),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppTheme.cardBorder),
                      ),
                      child: TextField(
                        controller: _msgController,
                        onSubmitted: (_) => _sendMessage(),
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppTheme.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Message...',
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _sendMessage,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.brandBlue,
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        size: 19,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}