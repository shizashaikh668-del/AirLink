import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../components/airlink_top_bar.dart';
import '../components/qr_connect_sheet.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';
import '../core/identity_manager.dart';
import '../services/offline/p2p_service.dart';
import 'chat_detail_page.dart';

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key});

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  final P2PService _p2p = P2PService.instance;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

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

  String _formatListTime(DateTime dt) {
    if (dt.millisecondsSinceEpoch == 0) return 'New';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _threadBadge(String peerId) {
    if (peerId.startsWith('PRJ-')) return 'PROJECT';
    if (peerId.startsWith('GRP-')) return 'GROUP';
    if (peerId == 'SAVED-SELF') return 'SAVED';
    return peerId;
  }

  void _openChatThread(String peerId, String peerName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatDetailPage(peerId: peerId, peerName: peerName),
      ),
    );
  }

  /// 6-Category Floating '+' Hub
  void _showSixCategoryHub() {
    final categories = [
      (
        id: 'new_id',
        title: 'New ID Chat',
        subtitle: 'Save AirLink ID & send/queue message',
        icon: Icons.person_add_alt_1_rounded,
        color: const Color(0xFF38BDF8),
      ),
      (
        id: 'group',
        title: 'Offline Group',
        subtitle: 'Create 2–10 device group room chat',
        icon: Icons.groups_rounded,
        color: const Color(0xFF22C55E),
      ),
      (
        id: 'project',
        title: 'New Project',
        subtitle: 'Workspace + Live HTML/Code preview',
        icon: Icons.folder_special_rounded,
        color: const Color(0xFFA855F7),
      ),
      (
        id: 'qr_scan',
        title: 'Scan QR & Save',
        subtitle: 'Instant pair & save peer ID via QR',
        icon: Icons.qr_code_scanner_rounded,
        color: const Color(0xFF60A5FA),
      ),
      (
        id: 'broadcast',
        title: 'Broadcast Notice',
        subtitle: 'Queue 1 message to all saved contacts',
        icon: Icons.campaign_rounded,
        color: const Color(0xFFF59E0B),
      ),
      (
        id: 'saved_notes',
        title: 'Saved Notes',
        subtitle: 'Personal vault for HTML files & notes',
        icon: Icons.bookmark_added_rounded,
        color: const Color(0xFFEC4899),
      ),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.cardBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Create or Start in AirLink',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Choose a category to start an offline chat, group, or live HTML project workspace',
              style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.55,
              ),
              itemCount: categories.length,
              itemBuilder: (context, index) {
                final item = categories[index];
                return InkWell(
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleCategoryTap(item.id);
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: item.color.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(item.icon, size: 19, color: item.color),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppTheme.textSecondary,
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
    );
  }

  void _handleCategoryTap(String categoryId) {
    switch (categoryId) {
      case 'new_id':
        _showEntityCreatorSheet(
          title: 'New Chat by AirLink ID',
          subtitle: 'Save friend ID (e.g. Sajid125) and send or queue an offline message.',
          primaryLabel: 'Friend AirLink ID (e.g. Sajid125)',
          secondaryLabel: 'Friend Display Name',
          messageLabel: 'First Message (Optional)',
          buttonText: 'Save & Open Chat',
          prefix: '',
        );
        break;
      case 'group':
        _showEntityCreatorSheet(
          title: 'Create Offline Group (2–10)',
          subtitle: 'Create a shared group channel for nearby AirLink devices.',
          primaryLabel: 'Group Code (e.g. TEAM01)',
          secondaryLabel: 'Group Name (e.g. Study Group)',
          messageLabel: 'Welcome / Group Notice (Optional)',
          buttonText: 'Create Offline Group',
          prefix: 'GRP-',
        );
        break;
      case 'project':
        _showEntityCreatorSheet(
          title: 'Create Project Workspace',
          subtitle: 'Save HTML, CSS, JS, or code files inside this project and view Live Preview anytime!',
          primaryLabel: 'Project Tag (e.g. WEB01)',
          secondaryLabel: 'Project Title (e.g. Portfolio HTML)',
          messageLabel: 'Project Goal / First Note (Optional)',
          buttonText: 'Create Project Workspace',
          prefix: 'PRJ-',
        );
        break;
      case 'qr_scan':
        QrConnectSheet.show(context, initialTab: 0);
        break;
      case 'broadcast':
        _showBroadcastComposer();
        break;
      case 'saved_notes':
        _p2p.registerChatPeer(
          'SAVED-SELF',
          peerName: 'Saved Notes & HTML Vault (${IdentityManager.airLinkId})',
        );
        _openChatThread(
          'SAVED-SELF',
          'Saved Notes & HTML Vault (${IdentityManager.airLinkId})',
        );
        break;
    }
  }

  void _showEntityCreatorSheet({
    required String title,
    required String subtitle,
    required String primaryLabel,
    required String secondaryLabel,
    required String messageLabel,
    required String buttonText,
    required String prefix,
  }) {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final msgCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.cardBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                    fontSize: 11.5, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: idCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: primaryLabel,
                  labelStyle: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 12),
                  filled: true,
                  fillColor: AppTheme.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: secondaryLabel,
                  labelStyle: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 12),
                  filled: true,
                  fillColor: AppTheme.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: msgCtrl,
                maxLines: 2,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: messageLabel,
                  labelStyle: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 12),
                  filled: true,
                  fillColor: AppTheme.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final rawId = idCtrl.text.trim();
                    if (rawId.isEmpty) return;
                    final fullId = prefix.isNotEmpty && !rawId.startsWith(prefix)
                        ? '$prefix$rawId'
                        : rawId;
                    final displayName = nameCtrl.text.trim().isNotEmpty
                        ? nameCtrl.text.trim()
                        : fullId;
                    final firstMsg = msgCtrl.text.trim();

                    _p2p.registerChatPeer(fullId, peerName: displayName);
                    if (firstMsg.isNotEmpty) {
                      await _p2p.sendChatMessageToPeer(
                        peerId: fullId,
                        peerName: displayName,
                        text: firstMsg,
                      );
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) {
                      _openChatThread(fullId, displayName);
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
                  icon: const Icon(Icons.check_circle_rounded, size: 18),
                  label: Text(
                    buttonText,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showBroadcastComposer() {
    final msgCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Broadcast Offline Notice',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Queue a notice to all ${_p2p.chatThreads.length} saved chats/contacts.',
              style: const TextStyle(
                  fontSize: 11.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: msgCtrl,
              maxLines: 3,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Write notice or update...',
                hintStyle: const TextStyle(color: AppTheme.textMuted),
                filled: true,
                fillColor: AppTheme.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final text = msgCtrl.text.trim();
                  if (text.isEmpty) return;
                  for (final t in _p2p.chatThreads) {
                    if (t.peerId != 'SAVED-SELF') {
                      await _p2p.sendChatMessageToPeer(
                        peerId: t.peerId,
                        peerName: t.peerName,
                        text: '[Broadcast] $text',
                      );
                    }
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF59E0B),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.campaign_rounded, size: 19),
                label: const Text(
                  'Send Broadcast to All',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allThreads = _p2p.chatThreads;
    final threads = _searchQuery.isEmpty
        ? allThreads
        : allThreads
            .where((t) =>
                t.peerName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                t.peerId.toLowerCase().contains(_searchQuery.toLowerCase()))
            .toList();

    return Scaffold(
      appBar: const AirLinkTopBar(title: 'Chats'),
      floatingActionButton: FloatingActionButton(
        onPressed: _showSixCategoryHub,
        backgroundColor: AppTheme.brandBlue,
        foregroundColor: Colors.white,
        tooltip: 'Create Chat, Group, or Project',
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: AppTheme.cardDecoration(radius: 12),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded,
                      size: 18, color: AppTheme.textMuted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) =>
                          setState(() => _searchQuery = v.trim()),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textPrimary,
                      ),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: 'Search chats, projects, or AirLink ID...',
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
          ),
          Expanded(
            child: threads.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppIcons.svg(
                            AppIcons.chats,
                            size: 44,
                            color: AppTheme.textMuted,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No Chats or Projects Yet',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Tap the + button below to create a Project Workspace, Offline Group, Saved HTML Vault, or ID Chat.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    itemCount: threads.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final thread = threads[index];
                      final badgeText = _threadBadge(thread.peerId);
                      final isProject = thread.peerId.startsWith('PRJ-');
                      final isGroup = thread.peerId.startsWith('GRP-');

                      return InkWell(
                        onTap: () =>
                            _openChatThread(thread.peerId, thread.peerName),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.all(13),
                          decoration: AppTheme.cardDecoration(radius: 16),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 23,
                                backgroundColor: isProject
                                    ? const Color(0x26A855F7)
                                    : (isGroup
                                        ? const Color(0x2622C55E)
                                        : const Color(0x260D6EFD)),
                                child: isProject
                                    ? const Icon(Icons.folder_special_rounded,
                                        color: Color(0xFFC084FC), size: 21)
                                    : (isGroup
                                        ? const Icon(Icons.groups_rounded,
                                            color: AppTheme.statusGreen,
                                            size: 21)
                                        : Text(
                                            _initialsFor(thread.peerName),
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF60A5FA),
                                            ),
                                          )),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            thread.peerName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          _formatListTime(thread.lastTimestamp),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        if (thread.hasPending) ...[
                                          const Icon(
                                            Icons.schedule_rounded,
                                            size: 13,
                                            color: Color(0xFFFBBF24),
                                          ),
                                          const SizedBox(width: 4),
                                        ],
                                        Expanded(
                                          child: Text(
                                            thread.hasPending
                                                ? 'Pending: ${thread.lastMessage}'
                                                : thread.lastMessage,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: thread.hasPending
                                                  ? const Color(0xFFFBBF24)
                                                  : AppTheme.textSecondary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppTheme.surfaceElevated,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            badgeText,
                                            style: const TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.textMuted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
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
    );
  }
}