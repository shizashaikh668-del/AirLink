import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../components/airlink_top_bar.dart';
import '../components/live_html_preview_page.dart';
import '../core/app_theme.dart';
import '../services/offline/p2p_service.dart';

class AirLinkNote {
  final String id;
  final String title;
  final String content;
  final bool isPinned;
  final bool isHtmlCode;
  final DateTime updatedAt;

  AirLinkNote({
    required this.id,
    required this.title,
    required this.content,
    this.isPinned = false,
    this.isHtmlCode = false,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'isPinned': isPinned,
        'isHtmlCode': isHtmlCode,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory AirLinkNote.fromJson(Map<String, dynamic> json) => AirLinkNote(
        id: json['id'] as String? ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        title: json['title'] as String? ?? 'Untitled Note',
        content: json['content'] as String? ?? '',
        isPinned: json['isPinned'] as bool? ?? false,
        isHtmlCode: json['isHtmlCode'] as bool? ?? false,
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

class FilesPage extends StatefulWidget {
  static final ValueNotifier<int> resetSignal = ValueNotifier<int>(0);

  static void resetToRoot() {
    resetSignal.value++;
  }

  const FilesPage({super.key});

  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  static const String _notesPrefsKey = 'airlink_offline_notes_v1';

  final P2PService _p2p = P2PService.instance;
  final TextEditingController _searchCtrl = TextEditingController();

  List<AirLinkNote> _notes = [];
  String _searchQuery = '';
  String _selectedFilter = 'All Notes'; // All Notes, Pinned, HTML / Code

  @override
  void initState() {
    super.initState();
    _loadNotes();
    _p2p.addListener(_onChanged);
    FilesPage.resetSignal.addListener(_onResetRoot);
  }

  void _onResetRoot() {
    if (mounted) {
      _searchCtrl.clear();
      setState(() {
        _searchQuery = '';
        _selectedFilter = 'All Notes';
      });
    }
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _p2p.removeListener(_onChanged);
    FilesPage.resetSignal.removeListener(_onResetRoot);
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_notesPrefsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        if (mounted) {
          setState(() {
            _notes = decoded
                .map((e) => AirLinkNote.fromJson(e as Map<String, dynamic>))
                .toList();
          });
        }
      } catch (_) {}
    }
  }

  Future<void> _saveNotes() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _notesPrefsKey,
      jsonEncode(_notes.map((n) => n.toJson()).toList()),
    );
  }

  bool _looksLikeHtml(String text) {
    final lower = text.toLowerCase();
    return lower.contains('<html') ||
        lower.contains('<!doctype') ||
        lower.contains('<div') ||
        lower.contains('<script') ||
        lower.contains('<style') ||
        lower.contains('<body');
  }

  Future<void> _openNoteEditor({AirLinkNote? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    bool isPinned = existing?.isPinned ?? false;
    bool isHtmlCode = existing?.isHtmlCode ?? false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                14,
                18,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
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
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Text(
                          existing == null ? 'New Offline Note' : 'Edit Note',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: isPinned ? 'Unpin' : 'Pin to Top',
                          onPressed: () =>
                              setModalState(() => isPinned = !isPinned),
                          icon: Icon(
                            isPinned
                                ? Icons.push_pin_rounded
                                : Icons.push_pin_outlined,
                            color: isPinned
                                ? const Color(0xFFFBBF24)
                                : AppTheme.textSecondary,
                            size: 20,
                          ),
                        ),
                        FilterChip(
                          selected: isHtmlCode,
                          label: const Text('HTML / Code'),
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isHtmlCode
                                ? Colors.white
                                : AppTheme.textSecondary,
                          ),
                          backgroundColor: AppTheme.surfaceElevated,
                          selectedColor: AppTheme.brandBlue,
                          onSelected: (val) =>
                              setModalState(() => isHtmlCode = val),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: titleCtrl,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Note Title (e.g. Study Notes, Wi-Fi Info, HTML Page)',
                        hintStyle: const TextStyle(
                            color: AppTheme.textMuted, fontSize: 13),
                        filled: true,
                        fillColor: AppTheme.surfaceElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: contentCtrl,
                      maxLines: 8,
                      minLines: 5,
                      onChanged: (val) {
                        if (!isHtmlCode && _looksLikeHtml(val)) {
                          setModalState(() => isHtmlCode = true);
                        }
                      },
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontFamily: isHtmlCode ? 'monospace' : null,
                      ),
                      decoration: InputDecoration(
                        hintText:
                            'Write your offline note, checklist, or paste HTML/CSS/JS code here...',
                        hintStyle: const TextStyle(
                            color: AppTheme.textMuted, fontSize: 13),
                        filled: true,
                        fillColor: AppTheme.surfaceElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (isHtmlCode || _looksLikeHtml(contentCtrl.text))
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async { final code = contentCtrl.text.trim();
                                if (code.isEmpty) return;
                                await _launchHtmlPreview(
                                  titleCtrl.text.trim().isEmpty
                                      ? 'HTML Live Preview'
                                      : titleCtrl.text.trim(),
                                  code,
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF38BDF8),
                                side: const BorderSide(
                                    color: Color(0xFF38BDF8)),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: const Icon(Icons.play_arrow_rounded,
                                  size: 18),
                              label: const Text(
                                'Run HTML',
                                style: TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        if (isHtmlCode || _looksLikeHtml(contentCtrl.text))
                          const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final title = titleCtrl.text.trim().isEmpty
                                  ? 'Quick Note'
                                  : titleCtrl.text.trim();
                              final body = contentCtrl.text.trim();
                              if (body.isEmpty) return;

                              final note = AirLinkNote(
                                id: existing?.id ??
                                    DateTime.now()
                                        .millisecondsSinceEpoch
                                        .toString(),
                                title: title,
                                content: body,
                                isPinned: isPinned,
                                isHtmlCode:
                                    isHtmlCode || _looksLikeHtml(body),
                                updatedAt: DateTime.now(),
                              );

                              setState(() {
                                _notes.removeWhere((n) => n.id == note.id);
                                _notes.insert(0, note);
                              });
                              await _saveNotes();
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.brandBlue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.save_rounded, size: 18),
                            label: const Text(
                              'Save Note Offline',
                              style: TextStyle(
                                  fontSize: 13.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _sendNoteToConnectedPeer(AirLinkNote note) async {
    if (!_p2p.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Connect to a device on Radar or QR first to send this note!',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Color(0xFF1E293B),
        ),
      );
      return;
    }

    if (note.isHtmlCode) {
      final safeName = note.title
          .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_')
          .toLowerCase();
      final payload =
          '::AIRLINK_FILE::${safeName.isEmpty ? 'note' : safeName}.html::${note.content}';
      await _p2p.sendChatMessage(payload);
    } else {
      await _p2p.sendChatMessage('Ã°Å¸â€œÂ *${note.title}*\n${note.content}');
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Sent "${note.title}" to ${_p2p.connectedPeerName ?? 'Peer'}',
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF1E293B),
      ),
    );
  }

  Future<void> _launchHtmlPreview(String rawTitle, String htmlCode) async {
    final safeName = (rawTitle.trim().isEmpty ? 'airlink_preview' : rawTitle.trim())
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    final fileName = '$safeName.html';
    final tempFile = File('${Directory.systemTemp.path}/$fileName');
    await tempFile.writeAsString(htmlCode);
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LiveHtmlPreviewPage(
          filePath: tempFile.path,
          fileName: fileName,
        ),
      ),
    );
  }
  String _formatDate(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${dt.day}/${dt.month}/${dt.year} Ã¢â‚¬Â¢ $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [..._notes]..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });

    final filtered = sorted.where((n) {
      if (_selectedFilter == 'Pinned' && !n.isPinned) return false;
      if (_selectedFilter == 'HTML / Code' && !n.isHtmlCode) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        return n.title.toLowerCase().contains(q) ||
            n.content.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final receivedHtmlFiles = _p2p.transferHistory
        .where((r) =>
            r.fileName.toLowerCase().endsWith('.html') ||
            r.fileName.toLowerCase().endsWith('.htm'))
        .toList();

    return Scaffold(
      appBar: AirLinkTopBar(
        title: 'AirLink Notes',
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              tooltip: 'Create New Note',
              onPressed: () => _openNoteEditor(),
              icon: const Icon(Icons.add_circle_rounded,
                  color: Color(0xFF38BDF8), size: 26),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openNoteEditor(),
        backgroundColor: AppTheme.brandBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.edit_note_rounded, size: 22),
        label: const Text(
          'New Note',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
        children: [
          // Search Bar
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: AppTheme.cardDecoration(radius: 14),
            child: Row(
              children: [
                const Icon(Icons.search_rounded,
                    size: 18, color: AppTheme.textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (val) => setState(() => _searchQuery = val),
                    style: const TextStyle(fontSize: 13, color: Colors.white),
                    decoration: const InputDecoration(
                      hintText: 'Search offline notes, code snippets...',
                      hintStyle:
                          TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                if (_searchQuery.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _searchCtrl.clear();
                      setState(() => _searchQuery = '');
                    },
                    child: const Icon(Icons.close_rounded,
                        size: 16, color: AppTheme.textSecondary),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Filter Pills
          Row(
            children: ['All Notes', 'Pinned', 'HTML / Code'].map((tab) {
              final active = _selectedFilter == tab;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(tab),
                  selected: active,
                  onSelected: (_) => setState(() => _selectedFilter = tab),
                  selectedColor: AppTheme.brandBlue,
                  backgroundColor: AppTheme.surfaceDark,
                  labelStyle: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : AppTheme.textSecondary,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),

          // Notes List or Clean Empty State
          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
              decoration: AppTheme.cardDecoration(radius: 18),
              child: Column(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0x1F0D6EFD),
                      border: Border.all(
                          color: AppTheme.brandBlue.withValues(alpha: 0.4)),
                    ),
                    child: const Icon(Icons.note_alt_rounded,
                        color: Color(0xFF38BDF8), size: 28),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No Offline Notes Yet',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Save personal notes, study points, or HTML/CSS/JS code offline and share anytime with friends.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () => _openNoteEditor(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.brandBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text(
                      'Create First Note',
                      style:
                          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            )
          else
            ...filtered.map((note) {
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceDark,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: note.isPinned
                        ? const Color(0xFFFBBF24).withValues(alpha: 0.45)
                        : AppTheme.cardBorder,
                  ),
                ),
                child: InkWell(
                  onTap: () => _openNoteEditor(existing: note),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (note.isPinned)
                            const Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: Icon(Icons.push_pin_rounded,
                                  size: 14, color: Color(0xFFFBBF24)),
                            ),
                          Expanded(
                            child: Text(
                              note.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          if (note.isHtmlCode)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0x1F38BDF8),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'HTML',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF38BDF8),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        note.content,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                          fontFamily: note.isHtmlCode ? 'monospace' : null,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text(
                            _formatDate(note.updatedAt),
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          const Spacer(),
                          if (note.isHtmlCode)
                            IconButton(
                              tooltip: 'Run Live HTML',
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              onPressed: () {
                                _launchHtmlPreview(note.title, note.content);
                              },
                              icon: const Icon(Icons.play_circle_fill_rounded,
                                  size: 20, color: Color(0xFF38BDF8)),
                            ),
                          IconButton(
                            tooltip: 'Copy Note',
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            onPressed: () {
                              Clipboard.setData(
                                  ClipboardData(text: note.content));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Note copied to clipboard',
                                      style: TextStyle(color: Colors.white)),
                                  backgroundColor: Color(0xFF1E293B),
                                  duration: Duration(seconds: 1),
                                ),
                              );
                            },
                            icon: const Icon(Icons.copy_rounded,
                                size: 17, color: AppTheme.textSecondary),
                          ),
                          IconButton(
                            tooltip: 'Send Offline to Peer',
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            onPressed: () => _sendNoteToConnectedPeer(note),
                            icon: const Icon(Icons.send_rounded,
                                size: 17, color: AppTheme.statusGreen),
                          ),
                          IconButton(
                            tooltip: 'Delete Note',
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.only(left: 6),
                            onPressed: () async {
                              setState(() {
                                _notes.removeWhere((n) => n.id == note.id);
                              });
                              await _saveNotes();
                            },
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 18, color: Color(0xFFF87171)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),

          // Received HTML/Code Snippets Section (if any were shared via Chat)
          if (receivedHtmlFiles.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Shared HTML / Code Projects',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            ...receivedHtmlFiles.map((rec) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: AppTheme.cardDecoration(radius: 14),
                child: Row(
                  children: [
                    const Icon(Icons.code_rounded,
                        color: Color(0xFF38BDF8), size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        rec.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final f = File(rec.localPath);
                        if (await f.exists() && context.mounted) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => LiveHtmlPreviewPage(
                                filePath: f.path,
                                fileName: rec.fileName,
                              ),
                            ),
                          );
                        }
                      },
                      child: const Text(
                        'Preview',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF38BDF8),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}