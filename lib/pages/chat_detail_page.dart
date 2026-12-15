import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../components/live_html_preview_page.dart';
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

  static const String _filePrefix = '::AIRLINK_FILE::';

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

    if (!sentNow && mounted && widget.peerId != 'SAVED-SELF') {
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

  Future<void> _attachHtmlOrProjectFile() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: false);
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.first;
    final path = picked.path;
    if (path == null) return;

    final file = File(path);
    if (!await file.exists()) return;

    // Copy into persistent AirLink vault folder so Live Preview always works offline
    final vaultDir = Directory('/storage/emulated/0/Download/AirLink/Projects');
    String savedPath = path;
    try {
      if (!await vaultDir.exists()) {
        await vaultDir.create(recursive: true);
      }
      final dest = File('${vaultDir.path}/${picked.name}');
      await file.copy(dest.path);
      savedPath = dest.path;
    } catch (_) {}

    await _p2p.sendChatMessageToPeer(
      peerId: widget.peerId,
      peerName: widget.peerName,
      text: '$_filePrefix${picked.name}|$savedPath',
    );

    if (_p2p.isConnected && widget.peerId != 'SAVED-SELF') {
      await _p2p.sendFiles([File(savedPath)]);
    }
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  bool _isPreviewableFile(String fileName) {
    final lower = fileName.toLowerCase();
    return lower.endsWith('.html') ||
        lower.endsWith('.htm') ||
        lower.endsWith('.css') ||
        lower.endsWith('.js') ||
        lower.endsWith('.json') ||
        lower.endsWith('.md') ||
        lower.endsWith('.dart') ||
        lower.endsWith('.py') ||
        lower.endsWith('.txt');
  }

  @override
  Widget build(BuildContext context) {
    final messages = _p2p.messagesForPeer(widget.peerId);
    final isProject = widget.peerId.startsWith('PRJ-');
    final isSavedSelf = widget.peerId == 'SAVED-SELF';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceDark,
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0x260D6EFD),
              child: Icon(
                isProject
                    ? Icons.folder_special_rounded
                    : (isSavedSelf
                        ? Icons.bookmark_added_rounded
                        : Icons.person_rounded),
                size: 18,
                color: const Color(0xFF60A5FA),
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
                    isProject
                        ? 'Project Workspace • Attach HTML for Live Preview'
                        : (isSavedSelf
                            ? 'Personal Vault • Live HTML & Code Runner'
                            : 'ID: ${widget.peerId} • Offline Queue Ready'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (!isSavedSelf)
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
              tooltip: 'Clear Thread',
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
                          const Icon(Icons.html_rounded,
                              size: 46, color: Color(0xFF38BDF8)),
                          const SizedBox(height: 10),
                          Text(
                            widget.peerName,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Tap the paperclip (📎) button below to save any .html, .css, .js, or code file and run its Live Preview offline!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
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
                      final isPending =
                          msg.isMe && msg.status == 'pending' && !isSavedSelf;
                      final isAttachedFile = msg.text.startsWith(_filePrefix);

                      String attachedName = '';
                      String attachedPath = '';
                      if (isAttachedFile) {
                        final payload = msg.text.substring(_filePrefix.length);
                        final splitIdx = payload.indexOf('|');
                        if (splitIdx != -1) {
                          attachedName = payload.substring(0, splitIdx);
                          attachedPath = payload.substring(splitIdx + 1);
                        }
                      }

                      return Align(
                        alignment: msg.isMe
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.80,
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
                              if (isAttachedFile) ...[
                                Row(
                                  children: [
                                    const Icon(Icons.code_rounded,
                                        size: 20, color: Colors.white),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        attachedName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_isPreviewableFile(attachedName)) ...[
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => LiveHtmlPreviewPage(
                                              filePath: attachedPath,
                                              fileName: attachedName,
                                            ),
                                          ),
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            Colors.black.withValues(alpha: 0.35),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 8),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                      ),
                                      icon: const Icon(
                                          Icons.play_circle_fill_rounded,
                                          size: 16,
                                          color: Color(0xFF38BDF8)),
                                      label: const Text(
                                        'Live Preview',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ] else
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
                                  if (msg.isMe && !isSavedSelf) ...[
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

          // Input Bar with Paperclip (Attach HTML/Code File) + Send
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 12, 10),
              decoration: const BoxDecoration(
                color: AppTheme.surfaceDark,
                border: Border(
                  top: BorderSide(color: AppTheme.cardBorder, width: 1),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _attachHtmlOrProjectFile,
                    icon: const Icon(Icons.attach_file_rounded,
                        color: Color(0xFF60A5FA), size: 22),
                    tooltip: 'Save/Send HTML or Code File for Live Preview',
                  ),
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
                          hintText: 'Write note or message...',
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