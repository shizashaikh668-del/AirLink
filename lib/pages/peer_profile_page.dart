import 'dart:io';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../components/live_html_preview_page.dart';
import '../core/app_theme.dart';
import '../services/offline/p2p_service.dart';

class PeerProfilePage extends StatefulWidget {
  final String peerId;
  final String peerName;
  final VoidCallback? onOpenSearchInChat;

  const PeerProfilePage({
    super.key,
    required this.peerId,
    required this.peerName,
    this.onOpenSearchInChat,
  });

  @override
  State<PeerProfilePage> createState() => _PeerProfilePageState();
}

class _PeerProfilePageState extends State<PeerProfilePage> {
  final P2PService _p2p = P2PService.instance;

  late String _displayName;
  String _peerBio = 'Offline AirLink Peer â€¢ Direct Wi-Fi Ready';
  bool _isBlocked = false;
  bool _isMuted = false;
  String _chatPin = '';
  String _disappearTimer = 'Off';
  int _accentIdx = 0;

  static const List<(String name, Color color)> _chatAccents = [
    ('Cyber Blue', Color(0xFF0D6EFD)),
    ('Emerald Matrix', Color(0xFF10B981)),
    ('Neon Violet', Color(0xFF8B5CF6)),
    ('Amber Pulse', Color(0xFFD97706)),
  ];

  @override
  void initState() {
    super.initState();
    _displayName = widget.peerName;
    _p2p.addListener(_onUpdate);
    _loadPeerMeta();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _p2p.removeListener(_onUpdate);
    super.dispose();
  }

  String _k(String suffix) => 'airlink_peer_${widget.peerId}_$suffix';

  Future<void> _loadPeerMeta() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _peerBio = prefs.getString(_k('bio')) ??
          (widget.peerId.startsWith('PRJ-')
              ? 'Project Workspace â€¢ Offline HTML & Code Collaboration'
              : (widget.peerId.startsWith('GRP-')
                  ? 'Offline Group Channel (2â€“10 Devices)'
                  : 'Offline AirLink Peer â€¢ Direct Wi-Fi Ready'));
      _isBlocked = prefs.getBool(_k('blocked')) ?? false;
      _isMuted = prefs.getBool(_k('muted')) ?? false;
      _chatPin = prefs.getString(_k('pin')) ?? '';
      _disappearTimer = prefs.getString(_k('disappear')) ?? 'Off';
      _accentIdx = prefs.getInt(_k('accent')) ?? 0;
    });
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

  Future<void> _editPeerName() async {
    final ctrl = TextEditingController(text: _displayName);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        title: const Text(
          'Edit Display Name',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: TextField(
          controller: ctrl,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: const InputDecoration(
            hintText: 'Enter custom name...',
            hintStyle: TextStyle(color: AppTheme.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final next = ctrl.text.trim();
              if (next.isNotEmpty) {
                setState(() => _displayName = next);
                _p2p.registerChatPeer(widget.peerId, peerName: next);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.brandBlue),
            child: const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _editPeerBio() async {
    final ctrl = TextEditingController(text: _peerBio);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        title: const Text(
          'Edit Bio / Note for Peer',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: TextField(
          controller: ctrl,
          maxLength: 80,
          style: const TextStyle(color: Colors.white, fontSize: 13.5),
          decoration: const InputDecoration(
            hintText: 'Add status or personal note...',
            hintStyle: TextStyle(color: AppTheme.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final val = ctrl.text.trim();
              if (val.isNotEmpty) {
                setState(() => _peerBio = val);
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString(_k('bio'), val);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.brandBlue),
            child: const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleChatLock() async {
    final ctrl = TextEditingController();
    if (_chatPin.isNotEmpty) {
      // Unlock / Remove PIN flow
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surfaceDark,
          title: const Text(
            'Remove Chat Lock',
            style: TextStyle(color: Colors.white, fontSize: 16),
          ),
          content: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            maxLength: 4,
            obscureText: true,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              letterSpacing: 6,
            ),
            decoration: const InputDecoration(
              hintText: 'Enter current 4-digit PIN',
              hintStyle: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
                letterSpacing: 0,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (ctrl.text.trim() == _chatPin) {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.remove(_k('pin'));
                  setState(() => _chatPin = '');
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Chat Lock removed',
                            style: TextStyle(color: Colors.white)),
                        backgroundColor: Color(0xFF1E293B),
                      ),
                    );
                  }
                } else if (ctx.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Incorrect PIN!',
                          style: TextStyle(color: Colors.white)),
                      backgroundColor: Color(0xFF7F1D1D),
                    ),
                  );
                }
              },
              style:
                  ElevatedButton.styleFrom(backgroundColor: AppTheme.brandBlue),
              child:
                  const Text('Unlock', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      return;
    }

    // Set New 4-Digit PIN
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        title: const Text(
          'Set 4-Digit Chat Lock PIN',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          maxLength: 4,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            letterSpacing: 6,
            fontWeight: FontWeight.w800,
          ),
          decoration: const InputDecoration(
            hintText: 'e.g. 1234',
            hintStyle: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
              letterSpacing: 0,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final pin = ctrl.text.trim();
              if (pin.length == 4) {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString(_k('pin'), pin);
                setState(() => _chatPin = pin);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Chat locked with 4-digit PIN!',
                          style: TextStyle(color: Colors.white)),
                      backgroundColor: Color(0xFF1E293B),
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.brandBlue),
            child: const Text('Lock Chat', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleBlockUser() async {
    final nextBlocked = !_isBlocked;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_k('blocked'), nextBlocked);
    setState(() => _isBlocked = nextBlocked);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nextBlocked
              ? 'Blocked $_displayName (${widget.peerId})'
              : 'Unblocked $_displayName (${widget.peerId})',
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor:
            nextBlocked ? const Color(0xFF7F1D1D) : const Color(0xFF14532D),
      ),
    );
  }

  Future<void> _sendFileFromProfile() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: false);
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.first;
    final path = picked.path;
    if (path == null) return;

    final file = File(path);
    if (!await file.exists()) return;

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
      peerName: _displayName,
      text: '::AIRLINK_FILE::${picked.name}|$savedPath',
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = _p2p.messagesForPeer(widget.peerId);
    final sharedFiles = messages
        .where((m) => m.text.startsWith('::AIRLINK_FILE::'))
        .map((m) {
          final raw = m.text.substring('::AIRLINK_FILE::'.length);
          final idx = raw.indexOf('|');
          if (idx == -1) return (name: raw, path: '');
          return (name: raw.substring(0, idx), path: raw.substring(idx + 1));
        })
        .toList();

    final isPeerOnline = _p2p.isConnected &&
        ((_p2p.connectedPeerName ?? '')
                .toLowerCase()
                .contains(widget.peerId.toLowerCase()) ||
            (_p2p.connectedPeerName ?? '')
                .toLowerCase()
                .contains(_displayName.toLowerCase()));

    final accentColor = _chatAccents[_accentIdx % _chatAccents.length].$2;

    return Scaffold(
      backgroundColor: AppTheme.bgBlack,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceDark,
        titleSpacing: 0,
        title: const Text(
          'Contact & Chat Info',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: _editPeerName,
            icon: const Icon(Icons.edit_rounded, size: 20),
            tooltip: 'Rename',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // 1. Peer Identity Hero Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: AppTheme.cardDecoration(radius: 22),
            child: Column(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: accentColor.withValues(alpha: 0.22),
                      child: Text(
                        _initialsFor(_displayName),
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 2,
                      bottom: 2,
                      child: Container(
                        width: 15,
                        height: 15,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _isBlocked
                              ? const Color(0xFFEF4444)
                              : (isPeerOnline
                                  ? AppTheme.statusGreen
                                  : const Color(0xFFFBBF24)),
                          border:
                              Border.all(color: AppTheme.surfaceDark, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _displayName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),

                // AirLink ID Copy Pill
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: widget.peerId));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Copied ID: ${widget.peerId}',
                          style: const TextStyle(color: Colors.white),
                        ),
                        backgroundColor: const Color(0xFF1E293B),
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0x1F0D6EFD),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.brandBlue.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'AirLink ID: ${widget.peerId}',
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
                const SizedBox(height: 10),

                // Editable Bio / Status Line
                GestureDetector(
                  onTap: _editPeerBio,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline_rounded,
                            size: 16, color: AppTheme.textSecondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _peerBio,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                        const Icon(Icons.edit_outlined,
                            size: 14, color: AppTheme.textMuted),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 2. Four Quick Action Buttons (Call | Send File | Search | Mute)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _QuickActionChip(
                      icon: Icons.call_rounded,
                      label: 'Audio Call',
                      color: AppTheme.statusGreen,
                      onTap: () async {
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
                    ),
                    _QuickActionChip(
                      icon: Icons.attach_file_rounded,
                      label: 'Send File',
                      color: const Color(0xFF38BDF8),
                      onTap: _sendFileFromProfile,
                    ),
                    _QuickActionChip(
                      icon: Icons.search_rounded,
                      label: 'Search',
                      color: const Color(0xFFA855F7),
                      onTap: () {
                        Navigator.pop(context);
                        widget.onOpenSearchInChat?.call();
                      },
                    ),
                    _QuickActionChip(
                      icon: _isMuted
                          ? Icons.notifications_off_rounded
                          : Icons.notifications_active_rounded,
                      label: _isMuted ? 'Unmute' : 'Mute',
                      color: const Color(0xFFF59E0B),
                      onTap: () async {
                        final next = !_isMuted;
                        setState(() => _isMuted = next);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool(_k('muted'), next);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Shared Media, HTML & Files Vault
          Container(
            padding: const EdgeInsets.all(15),
            decoration: AppTheme.cardDecoration(radius: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Shared Media, HTML & Docs',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '${sharedFiles.length} items',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (sharedFiles.isEmpty)
                  const Text(
                    'No files or HTML pages shared in this chat yet.',
                    style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                  )
                else
                  SizedBox(
                    height: 68,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: sharedFiles.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final f = sharedFiles[index];
                        return InkWell(
                          onTap: () {
                            if (f.path.isEmpty) return;
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => LiveHtmlPreviewPage(
                                  filePath: f.path,
                                  fileName: f.name,
                                ),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 145,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceElevated,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.cardBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.code_rounded,
                                    size: 18, color: Color(0xFF38BDF8)),
                                const SizedBox(height: 4),
                                Text(
                                  f.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4. Privacy, Chat Lock & Custom Theme Settings
          Container(
            decoration: AppTheme.cardDecoration(radius: 18),
            child: Column(
              children: [
                // 4-Digit Chat Lock Toggle
                ListTile(
                  onTap: _toggleChatLock,
                  leading: Icon(
                    _chatPin.isNotEmpty
                        ? Icons.lock_rounded
                        : Icons.lock_open_rounded,
                    color: _chatPin.isNotEmpty
                        ? const Color(0xFF38BDF8)
                        : AppTheme.textSecondary,
                  ),
                  title: Text(
                    _chatPin.isNotEmpty
                        ? 'Chat Locked (PIN Active)'
                        : 'Lock This Chat (4-Digit PIN)',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  subtitle: Text(
                    _chatPin.isNotEmpty
                        ? 'Tap to unlock or remove PIN protection'
                        : 'Require PIN before opening this conversation',
                    style: const TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                  trailing: Switch(
                    value: _chatPin.isNotEmpty,
                    activeThumbColor: AppTheme.brandBlue,
                    onChanged: (_) => _toggleChatLock(),
                  ),
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),

                // Chat Bubble Accent Theme
                ListTile(
                  onTap: () async {
                    final next = (_accentIdx + 1) % _chatAccents.length;
                    setState(() => _accentIdx = next);
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setInt(_k('accent'), next);
                  },
                  leading: Icon(Icons.color_lens_rounded, color: accentColor),
                  title: const Text(
                    'Chat Bubble Accent Theme',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  subtitle: Text(
                    _chatAccents[_accentIdx % _chatAccents.length].$1,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                  trailing: CircleAvatar(radius: 10, backgroundColor: accentColor),
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),

                // Disappearing Messages Timer
                ListTile(
                  onTap: () async {
                    const modes = ['Off', '1 Hour', '24 Hours'];
                    final next =
                        modes[(modes.indexOf(_disappearTimer) + 1) % modes.length];
                    setState(() => _disappearTimer = next);
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString(_k('disappear'), next);
                  },
                  leading: const Icon(Icons.auto_delete_rounded,
                      color: Color(0xFFF59E0B)),
                  title: const Text(
                    'Disappearing Messages',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  subtitle: Text(
                    _disappearTimer == 'Off'
                        ? 'Off (Messages saved permanently)'
                        : 'Auto-clear after $_disappearTimer',
                    style: const TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 5. Block / Unblock & Clear Actions
          Container(
            decoration: AppTheme.cardDecoration(radius: 18),
            child: Column(
              children: [
                ListTile(
                  onTap: _toggleBlockUser,
                  leading: Icon(
                    _isBlocked
                        ? Icons.check_circle_rounded
                        : Icons.block_rounded,
                    color: _isBlocked
                        ? AppTheme.statusGreen
                        : const Color(0xFFF87171),
                  ),
                  title: Text(
                    _isBlocked
                        ? 'Unblock $_displayName'
                        : 'Block $_displayName',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _isBlocked
                          ? AppTheme.statusGreen
                          : const Color(0xFFF87171),
                    ),
                  ),
                  subtitle: Text(
                    _isBlocked
                        ? 'Blocked â€” Tap to allow messages & files again'
                        : 'Stop receiving messages or files from this ID',
                    style: const TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),
                ListTile(
                  onTap: () async {
                    await _p2p.clearPeerChat(widget.peerId);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Conversation messages cleared',
                            style: TextStyle(color: Colors.white)),
                        backgroundColor: Color(0xFF1E293B),
                      ),
                    );
                  },
                  leading: const Icon(Icons.cleaning_services_rounded,
                      color: Color(0xFFFBBF24)),
                  title: const Text(
                    'Clear Chat History',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),
                ListTile(
                  onTap: () async {
                    await _p2p.removeChatPeer(widget.peerId);
                    if (!context.mounted) return;
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  leading: const Icon(Icons.delete_forever_rounded,
                      color: Color(0xFFF87171)),
                  title: const Text(
                    'Delete Contact & Conversation',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFF87171),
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

class _QuickActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}