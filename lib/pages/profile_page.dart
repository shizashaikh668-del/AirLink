import 'dart:io';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../components/airlink_top_bar.dart';
import '../components/qr_connect_sheet.dart';
import '../core/app_theme.dart';
import '../core/identity_manager.dart';
import '../models/transfer_record.dart';
import '../services/offline/p2p_service.dart';
import '../services/offline/notification_service.dart';
import '../services/offline/sonar_ping_service.dart';

class ProfilePage extends StatefulWidget {
  static final ValueNotifier<int> resetSignal = ValueNotifier<int>(0);

  static void resetToRoot() {
    resetSignal.value++;
  }

  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final P2PService _p2p = P2PService.instance;

  String _bioStatus = 'Offline P2P Ready ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ Instant Transfer';
  String _roomPin = '';
  String _avatarImagePath = '';
  bool _autoAcceptTrusted = true;
  int _avatarThemeIdx = 0;

  static const List<List<Color>> _avatarGradients = [
    [Color(0xFF0D6EFD), Color(0xFF38BDF8)],
    [Color(0xFF8B5CF6), Color(0xFFEC4899)],
    [Color(0xFF10B981), Color(0xFF06B6D4)],
    [Color(0xFFF59E0B), Color(0xFFEF4444)],
  ];

  @override
  void initState() {
    super.initState();
    _p2p.addListener(_onUpdate);
    IdentityManager.version.addListener(_onUpdate);
    _loadProfilePrefs();
  }

  Future<void> _loadProfilePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _bioStatus = prefs.getString('airlink_bio') ??
          'Offline P2P Ready ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ Instant Transfer';
      _roomPin = prefs.getString('airlink_room_pin') ?? '';
      _avatarImagePath = IdentityManager.avatarPath;
      _autoAcceptTrusted = prefs.getBool('airlink_auto_accept_trusted') ?? true;
      _avatarThemeIdx = prefs.getInt('airlink_avatar_theme') ?? 0;
    });
  }

  Future<void> _saveStringPref(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  Future<void> _pickProfilePhoto() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return;
    final pickedPath = result.files.first.path;
    if (pickedPath == null) return;

    final sourceFile = File(pickedPath);
    if (!await sourceFile.exists()) return;

    // Copy into persistent AirLink folder so avatar survives cache clears
    final avatarDir = Directory('/storage/emulated/0/Download/AirLink/.profile');
    String savedPath = pickedPath;
    try {
      if (!await avatarDir.exists()) {
        await avatarDir.create(recursive: true);
      }
      final ext = pickedPath.split('.').last;
      final dest = File('${avatarDir.path}/avatar.$ext');
      await sourceFile.copy(dest.path);
      savedPath = dest.path;
    } catch (_) {}

    setState(() => _avatarImagePath = savedPath);
    await _saveStringPref('airlink_avatar_path', savedPath);
  }

  Future<void> _cycleAvatarTheme() async {
    final next = (_avatarThemeIdx + 1) % _avatarGradients.length;
    setState(() => _avatarThemeIdx = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('airlink_avatar_theme', next);
  }

  void _showAvatarOptionsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.cardBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Customize Profile Avatar',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded,
                  color: Color(0xFF38BDF8)),
              title: const Text(
                'Choose Photo from Gallery',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                await _pickProfilePhoto();
              },
            ),
            ListTile(
              leading: const Icon(Icons.palette_rounded,
                  color: Color(0xFFA855F7)),
              title: const Text(
                'Switch Neon Gradient Theme',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                await _cycleAvatarTheme();
              },
            ),
            if (_avatarImagePath.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: Color(0xFFF87171)),
                title: const Text(
                  'Remove Profile Photo',
                  style: TextStyle(color: Color(0xFFF87171), fontSize: 14),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  setState(() => _avatarImagePath = '');
                  await _saveStringPref('airlink_avatar_path', '');
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showSavedContactsManager() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final threads = _p2p.chatThreads;
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.88,
          expand: false,
          builder: (_, scrollCtrl) => Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
            child: Column(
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
                Text(
                  'Saved Contacts, Groups & Projects (${threads.length})',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Permanently stored on your device until you remove them',
                  style:
                      TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: threads.isEmpty
                      ? const Center(
                          child: Text(
                            'No saved contacts or projects yet',
                            style: TextStyle(
                                color: AppTheme.textMuted, fontSize: 13),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollCtrl,
                          itemCount: threads.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final item = threads[idx];
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              decoration: AppTheme.cardDecoration(radius: 14),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 19,
                                    backgroundColor: const Color(0x260D6EFD),
                                    child: Text(
                                      _initialsFor(item.peerName),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF60A5FA),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.peerName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                        Text(
                                          'ID: ${item.peerId}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () {
                                      Clipboard.setData(
                                          ClipboardData(text: item.peerId));
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Copied ID: ${item.peerId}',
                                            style: const TextStyle(
                                                color: Colors.white),
                                          ),
                                          backgroundColor:
                                              const Color(0xFF1E293B),
                                          duration: const Duration(seconds: 1),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.copy_rounded,
                                        size: 18, color: Color(0xFF60A5FA)),
                                  ),
                                  IconButton(
                                    onPressed: () async {
                                      await _p2p.removeChatPeer(item.peerId);
                                      if (ctx.mounted) Navigator.pop(ctx);
                                    },
                                    icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 19,
                                        color: Color(0xFFF87171)),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _onUpdate() {
    if (mounted) {
      setState(() {
        _bioStatus = IdentityManager.bioStatus;
        _avatarImagePath = IdentityManager.avatarPath;
      });
    }
  }

  @override
  void dispose() {
    _p2p.removeListener(_onUpdate);
    IdentityManager.version.removeListener(_onUpdate);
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

  void _showEditBioDialog() {
    final ctrl = TextEditingController(text: _bioStatus);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        title: const Text(
          'Edit Status / Bio',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: TextField(
          controller: ctrl,
          maxLength: 60,
          style: const TextStyle(color: Colors.white, fontSize: 13.5),
          decoration: const InputDecoration(
            hintText: 'Write your offline status...',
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
                setState(() => _bioStatus = val);
                await IdentityManager.setBioStatus(val);
                await P2PService.instance.refreshIdentity();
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

  void _showRoomPinDialog() {
    final ctrl = TextEditingController(text: _roomPin);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        title: const Text(
          'Offline Room Security PIN',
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
            hintText: '4-digit PIN (leave empty to disable)',
            hintStyle: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
              letterSpacing: 0,
            ),
          ),
        ),
        actions: [
          if (_roomPin.isNotEmpty)
            TextButton(
              onPressed: () async {
                setState(() => _roomPin = '');
                await _saveStringPref('airlink_room_pin', '');
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Remove PIN',
                  style: TextStyle(color: Color(0xFFF87171))),
            ),
          ElevatedButton(
            onPressed: () async {
              final pin = ctrl.text.trim();
              setState(() => _roomPin = pin);
              await _saveStringPref('airlink_room_pin', pin);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.brandBlue),
            child: const Text('Save PIN', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalThreads = _p2p.chatThreads.length;
    final pendingCount = _p2p.chatMessages
        .where((m) => m.isMe && m.status == 'pending')
        .length;

    int totalSharedBytes = 0;
    for (final rec in _p2p.transferHistory) {
      totalSharedBytes += rec.fileSizeBytes;
    }

    final grad = _avatarGradients[_avatarThemeIdx % _avatarGradients.length];
    final hasPhoto =
        _avatarImagePath.isNotEmpty && File(_avatarImagePath).existsSync();

    return Scaffold(
      appBar: const AirLinkTopBar(title: 'Profile', showIdentityPill: false),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          // 1. Top Hero Identity Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: AppTheme.cardDecoration(radius: 22),
            child: Column(
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: _showAvatarOptionsSheet,
                      child: Stack(
                        children: [
                          Container(
                            width: 70,
                            height: 70,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: grad,
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.28),
                                width: 2,
                              ),
                              image: hasPhoto
                                  ? DecorationImage(
                                      image: FileImage(File(_avatarImagePath)),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            child: hasPhoto
                                ? null
                                : Center(
                                    child: Text(
                                      _initialsFor(IdentityManager.deviceName),
                                      style: const TextStyle(
                                        fontSize: 23,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceElevated,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppTheme.cardBorder),
                              ),
                              child: const Icon(Icons.camera_alt_rounded,
                                  size: 13, color: Color(0xFF38BDF8)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            IdentityManager.deviceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          GestureDetector(
                            onTap: _showEditBioDialog,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _bioStatus,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.edit_outlined,
                                    size: 12, color: AppTheme.textMuted),
                              ],
                            ),
                          ),
                          const SizedBox(height: 7),
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(
                                ClipboardData(text: IdentityManager.airLinkId),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Copied ID: ${IdentityManager.airLinkId}',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                  backgroundColor: const Color(0xFF1E293B),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0x1F0D6EFD),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppTheme.brandBlue
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'ID: ${IdentityManager.airLinkId}',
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
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            AirLinkTopBar.showEditIdentityDialog(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.brandBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.edit_rounded, size: 17),
                        label: const Text(
                          'Edit Profile & ID',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            QrConnectSheet.show(context, initialTab: 1),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.textPrimary,
                          side: const BorderSide(color: AppTheme.cardBorder),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.qr_code_2_rounded,
                            size: 18, color: Color(0xFF60A5FA)),
                        label: const Text(
                          'My QR Card',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Live Offline Activity & Data Volume Stats
          Row(
            children: [
              _StatCard(
                label: 'Data Shared',
                value: TransferRecord.formatBytes(totalSharedBytes),
                icon: Icons.swap_horiz_rounded,
                color: const Color(0xFF38BDF8),
              ),
              const SizedBox(width: 10),
              _StatCard(
                label: 'Saved Hubs',
                value: '$totalThreads',
                icon: Icons.people_alt_rounded,
                color: AppTheme.statusGreen,
              ),
              const SizedBox(width: 10),
              _StatCard(
                label: 'Pending Queue',
                value: '$pendingCount',
                icon: Icons.schedule_rounded,
                color: const Color(0xFFFBBF24),
              ),
            ],
          ),
          const SizedBox(height: 18),

          const Text(
            'Security, Contacts & Offline Controls',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),

          // 3. Security & Hardware Controls Card
          Container(
            decoration: AppTheme.cardDecoration(radius: 18),
            child: Column(
              children: [
                ListTile(
                  onTap: _showSavedContactsManager,
                  leading: const Icon(Icons.contacts_rounded,
                      color: Color(0xFF60A5FA)),
                  title: const Text(
                    'Saved Contacts & Projects',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    '$totalThreads saved IDs, groups & workspaces',
                    style: const TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded,
                      color: AppTheme.textMuted),
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),
                SwitchListTile(
                  value: _autoAcceptTrusted,
                  activeThumbColor: AppTheme.brandBlue,
                  title: const Text(
                    'Auto-Accept from Saved Friends',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'Automatically receive & save files from saved peers',
                    style: TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                  onChanged: (val) async {
                    setState(() => _autoAcceptTrusted = val);
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('airlink_auto_accept_trusted', val);
                  },
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),
                SwitchListTile(
                  value: IdentityManager.autoReconnect,
                  activeThumbColor: AppTheme.brandBlue,
                  title: const Text(
                    'Auto-Radar & Queue Sync',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'Automatically send pending messages when peers connect',
                    style: TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                  onChanged: (val) async {
                    await IdentityManager.setAutoReconnect(val);
                    setState(() {});
                  },
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),
                SwitchListTile(
                  value: NotificationService.isEnabled,
                  activeThumbColor: AppTheme.brandBlue,
                  title: const Text(
                    'System Push Notifications',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'Alert on received files, messages, calls & peer connect',
                    style: TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                  onChanged: (val) async {
                    await NotificationService.setEnabled(val);
                    setState(() {});
                  },
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),
                SwitchListTile(
                  value: SonarPingService.isSoundEnabled,
                  activeThumbColor: AppTheme.brandBlue,
                  title: const Text(
                    'Sonar Radar "Tit" Ping Sound',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'Play acoustic sonar tone when a new device appears',
                    style: TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                  onChanged: (val) async {
                    setState(() => SonarPingService.isSoundEnabled = val);
                    if (val) await SonarPingService.playRadarPing();
                  },
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),
                ListTile(
                  onTap: _showRoomPinDialog,
                  leading:
                      const Icon(Icons.lock_rounded, color: Color(0xFF38BDF8)),
                  title: const Text(
                    'Offline Room Security PIN',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    _roomPin.isEmpty
                        ? 'Open room (Tap to set 4-digit PIN)'
                        : 'Protected with PIN: $_roomPin',
                    style: const TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded,
                      color: AppTheme.textMuted),
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),
                const ListTile(
                  leading: Icon(Icons.folder_special_rounded,
                      color: AppTheme.statusGreen),
                  title: Text(
                    'Default Offline Save Path',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    '/storage/emulated/0/Download/AirLink',
                    style: TextStyle(
                        fontSize: 11.5, color: AppTheme.textSecondary),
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

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: AppTheme.cardDecoration(radius: 16),
        child: Column(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}