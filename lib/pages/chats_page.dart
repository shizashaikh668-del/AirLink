import 'package:flutter/material.dart';
import '../components/airlink_top_bar.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';
import '../services/offline/p2p_service.dart';

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key});

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  final P2PService _p2p = P2PService.instance;
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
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

    if (!_p2p.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Connect to a peer or Group Room on Home Radar first!'),
          backgroundColor: AppTheme.surfaceElevated,
        ),
      );
      return;
    }

    _msgController.clear();
    await _p2p.sendChatMessage(text);
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final messages = _p2p.chatMessages;
    final roomCount = _p2p.roomMemberCount;

    return Scaffold(
      appBar: AirLinkTopBar(
        title: 'Offline Chat',
                actions: [
          IconButton(
            onPressed: () async {
              if (!_p2p.isConnected) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Connect to a peer on Home Radar first!'),
                    backgroundColor: AppTheme.surfaceElevated,
                  ),
                );
                return;
              }
              await _p2p.startVoiceCall();
            },
            icon: const Icon(Icons.call_rounded, color: AppTheme.statusGreen, size: 21),
            tooltip: 'Offline Voice Call',
          ),
          if (messages.isNotEmpty)
            IconButton(
              onPressed: () => _p2p.clearChats(),
              icon: const Icon(Icons.delete_outline_rounded, size: 21),
              tooltip: 'Clear Chat History',
            ),
        ],
      ),
      body: Column(
        children: [
          // Group Room / Peer Connection Status Header
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: AppTheme.cardDecoration(radius: 14),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: _p2p.isConnected
                        ? AppTheme.statusGreenBg
                        : const Color(0x1F0D6EFD),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    roomCount > 2
                        ? Icons.groups_rounded
                        : Icons.chat_bubble_rounded,
                    size: 18,
                    color: _p2p.isConnected
                        ? AppTheme.statusGreen
                        : AppTheme.brandBlue,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _p2p.isConnected
                            ? (_p2p.connectedPeerName ?? 'Offline Room')
                            : 'Offline Chat & Group Room (2â€“10)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _p2p.isConnected
                            ? '$roomCount device(s) active â€¢ Zero Internet'
                            : 'Pair devices on Home Radar to chat without SIM/Wi-Fi',
                        style: TextStyle(
                          fontSize: 11,
                          color: _p2p.isConnected
                              ? AppTheme.statusGreen
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Chat Messages List
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcons.svg(
                          AppIcons.chats,
                          size: 42,
                          color: AppTheme.textMuted,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'No Offline Messages Yet',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Messages are saved locally & work without internet.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[index];
                      return Align(
                        alignment: msg.isMe
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.76,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: msg.isMe
                                ? AppTheme.brandBlue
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
                              if (!msg.isMe) ...[
                                Text(
                                  msg.senderAirId.isNotEmpty
                                      ? '${msg.senderName} â€¢ ${msg.senderAirId}'
                                      : msg.senderName,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF60A5FA),
                                  ),
                                ),
                                const SizedBox(height: 3),
                              ],
                              Text(
                                msg.text,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Align(
                                alignment: Alignment.bottomRight,
                                child: Text(
                                  _formatTime(msg.timestamp),
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: msg.isMe
                                        ? Colors.white.withValues(alpha: 0.78)
                                        : AppTheme.textMuted,
                                  ),
                                ),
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
                          hintText: 'Type offline message...',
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