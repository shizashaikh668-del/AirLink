import 'dart:async';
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
  String _selectedFilter = 'All Notes';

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

  Future<void> _saveNotesList() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _notesPrefsKey,
      jsonEncode(_notes.map((n) => n.toJson()).toList()),
    );
  }

  Future<void> _upsertNote(AirLinkNote note) async {
    if (!mounted) return;
    setState(() {
      _notes.removeWhere((n) => n.id == note.id);
      _notes.insert(0, note);
    });
    await _saveNotesList();
  }

  Future<void> _deleteNoteById(String id) async {
    if (!mounted) return;
    setState(() {
      _notes.removeWhere((n) => n.id == id);
    });
    await _saveNotesList();
  }

  Future<void> _openFullScreenNote({AirLinkNote? existing}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _FullScreenNoteEditorPage(
          existingNote: existing,
          onAutoSave: _upsertNote,
          onDelete: _deleteNoteById,
          onSendToPeer: _sendNoteToConnectedPeer,
        ),
      ),
    );
  }

  Future<void> _sendNoteToConnectedPeer(AirLinkNote note) async {
    if (!_p2p.isConnected) {
      if (!mounted) return;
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
      await _p2p.sendChatMessage('📝 *${note.title}*\n${note.content}');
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
    final safeName =
        (rawTitle.trim().isEmpty ? 'airlink_preview' : rawTitle.trim())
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
    return '${dt.day}/${dt.month}/${dt.year} • $h:$m';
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
            padding: const EdgeInsets.only(right: 10),
            child: IconButton(
              tooltip: 'Create New Note',
              onPressed: () => _openFullScreenNote(),
              icon: const Icon(
                Icons.add_circle_rounded,
                color: Color(0xFF38BDF8),
                size: 27,
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openFullScreenNote(),
        backgroundColor: AppTheme.brandBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded, size: 22),
        label: const Text(
          'New Note',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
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
                      hintText: 'Search notes by title or content...',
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

          // Filter Chips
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

          // Notes Cards List
          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              decoration: AppTheme.cardDecoration(radius: 18),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0x1F0D6EFD),
                      border: Border.all(
                          color: AppTheme.brandBlue.withValues(alpha: 0.4)),
                    ),
                    child: const Icon(Icons.description_rounded,
                        color: Color(0xFF38BDF8), size: 28),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No Notes Yet',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tap + New Note to open the full-screen auto-save editor for notes, lists, or HTML/CSS/JS code.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () => _openFullScreenNote(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.brandBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text(
                      'Write New Note',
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
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openFullScreenNote(existing: note),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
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
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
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
                            const SizedBox(width: 4),
                            const Icon(Icons.open_in_full_rounded,
                                size: 15, color: AppTheme.textMuted),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          note.content.isEmpty
                              ? 'Tap to write content...'
                              : note.content,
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
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                onPressed: () => _launchHtmlPreview(
                                    note.title, note.content),
                                icon: const Icon(
                                    Icons.play_circle_fill_rounded,
                                    size: 20,
                                    color: Color(0xFF38BDF8)),
                              ),
                            IconButton(
                              tooltip: 'Copy Note',
                              constraints: const BoxConstraints(),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              onPressed: () {
                                Clipboard.setData(
                                    ClipboardData(text: note.content));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Note copied',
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
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              onPressed: () => _sendNoteToConnectedPeer(note),
                              icon: const Icon(Icons.send_rounded,
                                  size: 17, color: AppTheme.statusGreen),
                            ),
                            IconButton(
                              tooltip: 'Delete Note',
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.only(left: 6),
                              onPressed: () => _deleteNoteById(note.id),
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 18, color: Color(0xFFF87171)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

          // Shared HTML / Code Projects Section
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

class _FullScreenNoteEditorPage extends StatefulWidget {
  final AirLinkNote? existingNote;
  final Future<void> Function(AirLinkNote note) onAutoSave;
  final Future<void> Function(String id) onDelete;
  final Future<void> Function(AirLinkNote note) onSendToPeer;

  const _FullScreenNoteEditorPage({
    this.existingNote,
    required this.onAutoSave,
    required this.onDelete,
    required this.onSendToPeer,
  });

  @override
  State<_FullScreenNoteEditorPage> createState() =>
      _FullScreenNoteEditorPageState();
}

class _FullScreenNoteEditorPageState extends State<_FullScreenNoteEditorPage> {
  late final String _noteId;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;
  late bool _isPinned;
  late bool _isHtmlCode;
  Timer? _debounce;
  String _saveStatus = 'Auto-save ready';

  @override
  void initState() {
    super.initState();
    _noteId = widget.existingNote?.id ??
        DateTime.now().millisecondsSinceEpoch.toString();
    _titleCtrl =
        TextEditingController(text: widget.existingNote?.title ?? '');
    _contentCtrl =
        TextEditingController(text: widget.existingNote?.content ?? '');
    _isPinned = widget.existingNote?.isPinned ?? false;
    _isHtmlCode = widget.existingNote?.isHtmlCode ?? false;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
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

  AirLinkNote _buildCurrentNote() {
    final rawTitle = _titleCtrl.text.trim();
    final body = _contentCtrl.text;
    final resolvedTitle = rawTitle.isNotEmpty
        ? rawTitle
        : (body.trim().isNotEmpty
            ? body.trim().split('\n').first.take(36)
            : 'Untitled Note');
    return AirLinkNote(
      id: _noteId,
      title: resolvedTitle,
      content: body,
      isPinned: _isPinned,
      isHtmlCode: _isHtmlCode || _looksLikeHtml(body),
      updatedAt: DateTime.now(),
    );
  }

  void _scheduleAutoSave() {
    if (_titleCtrl.text.trim().isEmpty && _contentCtrl.text.trim().isEmpty) {
      return;
    }
    if (!_isHtmlCode && _looksLikeHtml(_contentCtrl.text)) {
      _isHtmlCode = true;
    }
    setState(() => _saveStatus = 'Saving...');
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      await _commitSaveNow();
    });
  }

  Future<void> _commitSaveNow() async {
    if (_titleCtrl.text.trim().isEmpty && _contentCtrl.text.trim().isEmpty) {
      return;
    }
    final note = _buildCurrentNote();
    await widget.onAutoSave(note);
    if (mounted) {
      setState(() => _saveStatus = 'Saved automatically ✓');
    }
  }

  Future<void> _runLiveHtml() async {
    await _commitSaveNow();
    final note = _buildCurrentNote();
    if (note.content.trim().isEmpty) return;
    final safeName = note.title.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    final fileName = '${safeName.isEmpty ? 'note' : safeName}.html';
    final tempFile = File('${Directory.systemTemp.path}/$fileName');
    await tempFile.writeAsString(note.content);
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

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        _debounce?.cancel();
        if (_titleCtrl.text.trim().isNotEmpty ||
            _contentCtrl.text.trim().isNotEmpty) {
          unawaited(widget.onAutoSave(_buildCurrentNote()));
        }
      },
      child: Scaffold(
        backgroundColor: AppTheme.bgBlack,
        appBar: AppBar(
          backgroundColor: AppTheme.bgBlack,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () async {
              _debounce?.cancel();
              await _commitSaveNow();
              if (context.mounted) Navigator.pop(context);
            },
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'AirLink Note',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              Text(
                _saveStatus,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.statusGreen,
                ),
              ),
            ],
          ),
          actions: [
            if (_isHtmlCode || _looksLikeHtml(_contentCtrl.text))
              IconButton(
                tooltip: 'Run Live HTML',
                onPressed: _runLiveHtml,
                icon: const Icon(Icons.play_circle_fill_rounded,
                    color: Color(0xFF38BDF8), size: 24),
              ),
            IconButton(
              tooltip: _isPinned ? 'Unpin' : 'Pin Note',
              onPressed: () async {
                setState(() => _isPinned = !_isPinned);
                await _commitSaveNow();
              },
              icon: Icon(
                _isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                color: _isPinned
                    ? const Color(0xFFFBBF24)
                    : AppTheme.textSecondary,
                size: 21,
              ),
            ),
            IconButton(
              tooltip: 'Send Offline to Peer',
              onPressed: () async {
                await _commitSaveNow();
                await widget.onSendToPeer(_buildCurrentNote());
              },
              icon: const Icon(Icons.send_rounded,
                  color: AppTheme.statusGreen, size: 20),
            ),
            if (widget.existingNote != null)
              IconButton(
                tooltip: 'Delete Note',
                onPressed: () async {
                  await widget.onDelete(_noteId);
                  if (context.mounted) Navigator.pop(context);
                },
                icon: const Icon(Icons.delete_outline_rounded,
                    color: Color(0xFFF87171), size: 21),
              ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            children: [
              // Title Input
              TextField(
                controller: _titleCtrl,
                onChanged: (_) => _scheduleAutoSave(),
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
                decoration: const InputDecoration(
                  hintText: 'Note Title...',
                  hintStyle: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMuted,
                  ),
                  border: InputBorder.none,
                ),
              ),
              const Divider(color: AppTheme.cardBorder, height: 14),

              // Full-Screen Body / Code Editor
              Expanded(
                child: TextField(
                  controller: _contentCtrl,
                  onChanged: (_) => _scheduleAutoSave(),
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: AppTheme.textPrimary,
                    fontFamily: _isHtmlCode ? 'monospace' : null,
                  ),
                  decoration: const InputDecoration(
                    hintText:
                        'Start writing your note, study points, or HTML/CSS/JS code...\nEverything saves automatically.',
                    hintStyle: TextStyle(
                      fontSize: 14,
                      color: AppTheme.textMuted,
                    ),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension _StringTakeExt on String {
  String take(int count) => length <= count ? this : substring(0, count);
}