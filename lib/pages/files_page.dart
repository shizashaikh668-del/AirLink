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
  final String docType; // 'Note', 'Presentation', 'Sheet'
  final String fontFamily; // 'sans', 'serif', 'mono'
  final int textColorValue;
  final int bgColorValue;
  final double lineSpacing;
  final String textAlign; // 'left', 'center', 'right'
  final bool isPinned;
  final bool isFavorite;
  final String lockPin; // 4-digit PIN if locked, empty if unlocked
  final bool isHtmlCode;
  final DateTime updatedAt;

  AirLinkNote({
    required this.id,
    required this.title,
    required this.content,
    this.docType = 'Note',
    this.fontFamily = 'sans',
    this.textColorValue = 0xFFF8FAFC,
    this.bgColorValue = 0xFF0F172A,
    this.lineSpacing = 1.5,
    this.textAlign = 'left',
    this.isPinned = false,
    this.isFavorite = false,
    this.lockPin = '',
    this.isHtmlCode = false,
    required this.updatedAt,
  });

  bool get isLocked => lockPin.isNotEmpty;

  AirLinkNote copyWith({
    String? title,
    String? content,
    String? docType,
    String? fontFamily,
    int? textColorValue,
    int? bgColorValue,
    double? lineSpacing,
    String? textAlign,
    bool? isPinned,
    bool? isFavorite,
    String? lockPin,
    bool? isHtmlCode,
    DateTime? updatedAt,
  }) {
    return AirLinkNote(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      docType: docType ?? this.docType,
      fontFamily: fontFamily ?? this.fontFamily,
      textColorValue: textColorValue ?? this.textColorValue,
      bgColorValue: bgColorValue ?? this.bgColorValue,
      lineSpacing: lineSpacing ?? this.lineSpacing,
      textAlign: textAlign ?? this.textAlign,
      isPinned: isPinned ?? this.isPinned,
      isFavorite: isFavorite ?? this.isFavorite,
      lockPin: lockPin ?? this.lockPin,
      isHtmlCode: isHtmlCode ?? this.isHtmlCode,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'docType': docType,
        'fontFamily': fontFamily,
        'textColorValue': textColorValue,
        'bgColorValue': bgColorValue,
        'lineSpacing': lineSpacing,
        'textAlign': textAlign,
        'isPinned': isPinned,
        'isFavorite': isFavorite,
        'lockPin': lockPin,
        'isHtmlCode': isHtmlCode,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory AirLinkNote.fromJson(Map<String, dynamic> json) => AirLinkNote(
        id: json['id'] as String? ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        title: json['title'] as String? ?? 'Untitled File',
        content: json['content'] as String? ?? '',
        docType: json['docType'] as String? ?? 'Note',
        fontFamily: json['fontFamily'] as String? ?? 'sans',
        textColorValue: json['textColorValue'] as int? ?? 0xFFF8FAFC,
        bgColorValue: json['bgColorValue'] as int? ?? 0xFF0F172A,
        lineSpacing: (json['lineSpacing'] as num?)?.toDouble() ?? 1.5,
        textAlign: json['textAlign'] as String? ?? 'left',
        isPinned: json['isPinned'] as bool? ?? false,
        isFavorite: json['isFavorite'] as bool? ?? false,
        lockPin: json['lockPin'] as String? ?? '',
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
  static const MethodChannel _shareChannel =
      MethodChannel('com.sajid.airlink/share');

  final P2PService _p2p = P2PService.instance;
  final TextEditingController _searchCtrl = TextEditingController();

  List<AirLinkNote> _notes = [];
  String _searchQuery = '';
  String _selectedFilter = 'All Files';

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
        _selectedFilter = 'All Files';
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

  Future<File?> _writeNoteToExportFile(AirLinkNote note) async {
    try {
      final dir = Directory('/storage/emulated/0/Download/AirLink/Notes');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final safeName = note.title
          .replaceAll(RegExp(r'[^a-zA-Z0-9_\-\s]'), '')
          .trim()
          .replaceAll(RegExp(r'\s+'), '_');
      final base = safeName.isEmpty ? 'AirLink_Doc_${note.id}' : safeName;
      final ext = (note.isHtmlCode || note.docType == 'Presentation')
          ? 'html'
          : 'txt';
      final file = File('${dir.path}/$base.$ext');
      if (ext == 'html') {
        await file.writeAsString(_renderAsHtmlDocument(note));
      } else {
        await file.writeAsString('${note.title}\n${'=' * 24}\n\n${note.content}');
      }
      return file;
    } catch (_) {
      return null;
    }
  }

  Future<void> _upsertNote(AirLinkNote note) async {
    if (!mounted) return;
    setState(() {
      _notes.removeWhere((n) => n.id == note.id);
      _notes.insert(0, note);
    });
    await _saveNotesList();
    unawaited(_writeNoteToExportFile(note));
  }

  Future<void> _deleteNoteById(String id) async {
    if (!mounted) return;
    setState(() {
      _notes.removeWhere((n) => n.id == id);
    });
    await _saveNotesList();
  }

  Future<bool> _verifyLockIfNeeded(AirLinkNote note) async {
    if (!note.isLocked) return true;
    final pinCtrl = TextEditingController();
    bool unlocked = false;

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.lock_rounded, color: Color(0xFFFBBF24), size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Unlock "${note.title}"',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white),
              ),
            ),
          ],
        ),
        content: TextField(
          controller: pinCtrl,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 4,
          autofocus: true,
          style: const TextStyle(
              color: Colors.white, fontSize: 18, letterSpacing: 6),
          decoration: InputDecoration(
            labelText: 'Enter 4-Digit PIN',
            labelStyle:
                const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            filled: true,
            fillColor: AppTheme.surfaceElevated,
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              if (pinCtrl.text.trim() == note.lockPin) {
                unlocked = true;
                Navigator.pop(ctx);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Incorrect PIN!',
                        style: TextStyle(color: Colors.white)),
                    backgroundColor: Color(0xFF991B1B),
                    duration: Duration(seconds: 1),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.brandBlue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Unlock'),
          ),
        ],
      ),
    );
    return unlocked;
  }

  Future<void> _configureProjectLock(AirLinkNote note) async {
    if (note.isLocked) {
      final ok = await _verifyLockIfNeeded(note);
      if (!ok) return;
      await _upsertNote(note.copyWith(lockPin: ''));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lock removed from "${note.title}"',
              style: const TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF1E293B),
        ),
      );
      return;
    }

    final pinCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Set 4-Digit Project Lock',
          style: TextStyle(
              fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
        ),
        content: TextField(
          controller: pinCtrl,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 4,
          autofocus: true,
          style: const TextStyle(
              color: Colors.white, fontSize: 18, letterSpacing: 6),
          decoration: InputDecoration(
            labelText: 'Create 4-Digit PIN',
            labelStyle:
                const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            filled: true,
            fillColor: AppTheme.surfaceElevated,
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () async {
              final pin = pinCtrl.text.trim();
              if (pin.length != 4) return;
              Navigator.pop(ctx);
              await _upsertNote(note.copyWith(lockPin: pin));
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Locked "${note.title}" with PIN',
                      style: const TextStyle(color: Colors.white)),
                  backgroundColor: const Color(0xFF1E293B),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.brandBlue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Lock Project'),
          ),
        ],
      ),
    );
  }

  Future<void> _shareToExternalApps(AirLinkNote note) async {
    final exported = await _writeNoteToExportFile(note);
    final shareText = '${note.title}\n\n${note.content}';
    try {
      await _shareChannel.invokeMethod('shareProject', {
        'filePath': exported?.path ?? '',
        'text': shareText,
        'title': note.title,
      });
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: shareText));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Copied project text to share anywhere!',
              style: TextStyle(color: Colors.white)),
          backgroundColor: Color(0xFF1E293B),
        ),
      );
    }
  }

  Future<void> _showProjectLongPressMenu(AirLinkNote note) async {
    HapticFeedback.heavyImpact();
    await showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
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
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      _iconForDocType(note.docType),
                      color: _colorForDocType(note.docType),
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            note.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            '${note.docType} Project • Choose an action',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(color: AppTheme.cardBorder, height: 22),

                // 1. Favourite
                ListTile(
                  leading: Icon(
                    note.isFavorite
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: const Color(0xFFFBBF24),
                  ),
                  title: Text(
                    note.isFavorite
                        ? 'Remove from Favourites'
                        : 'Add to Favourites',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _upsertNote(
                        note.copyWith(isFavorite: !note.isFavorite));
                  },
                ),

                // 2. Pin to Top
                ListTile(
                  leading: Icon(
                    note.isPinned
                        ? Icons.push_pin_rounded
                        : Icons.push_pin_outlined,
                    color: const Color(0xFF38BDF8),
                  ),
                  title: Text(
                    note.isPinned ? 'Unpin Project' : 'Pin Project to Top',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _upsertNote(note.copyWith(isPinned: !note.isPinned));
                  },
                ),

                // 3. Lock / Unlock with PIN
                ListTile(
                  leading: Icon(
                    note.isLocked
                        ? Icons.lock_open_rounded
                        : Icons.lock_rounded,
                    color: const Color(0xFFA855F7),
                  ),
                  title: Text(
                    note.isLocked
                        ? 'Unlock / Remove PIN Lock'
                        : 'Lock Project with PIN',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _configureProjectLock(note);
                  },
                ),

                // 4. Share to WhatsApp, Telegram & Other Platforms
                ListTile(
                  leading: const Icon(
                    Icons.share_rounded,
                    color: AppTheme.statusGreen,
                  ),
                  title: const Text(
                    'Share (WhatsApp, Telegram & More)',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Send project file or text to any app',
                    style: TextStyle(
                        color: AppTheme.textSecondary, fontSize: 11.5),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final ok = await _verifyLockIfNeeded(note);
                    if (!ok) return;
                    await _shareToExternalApps(note);
                  },
                ),

                // 5. Delete Project
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: Color(0xFFF87171),
                  ),
                  title: const Text(
                    'Delete Project',
                    style: TextStyle(
                        color: Color(0xFFF87171), fontWeight: FontWeight.w700),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final ok = await _verifyLockIfNeeded(note);
                    if (!ok) return;
                    await _deleteNoteById(note.id);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _renderAsHtmlDocument(AirLinkNote note) {
    if (note.isHtmlCode &&
        (note.content.toLowerCase().contains('<html') ||
            note.content.toLowerCase().contains('<!doctype'))) {
      return note.content;
    }

    final textHex =
        '#${(note.textColorValue & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final bgHex =
        '#${(note.bgColorValue & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final fontCss = note.fontFamily == 'serif'
        ? 'Georgia, "Times New Roman", serif'
        : (note.fontFamily == 'mono'
            ? '"Courier New", monospace'
            : 'system-ui, -apple-system, Roboto, sans-serif');

    final slides = note.content.split('--- SLIDE ---');
    final buffer = StringBuffer()
      ..writeln('<!DOCTYPE html><html><head><meta charset="utf-8">')
      ..writeln(
          '<meta name="viewport" content="width=device-width, initial-scale=1">')
      ..writeln('<title>${_escapeHtml(note.title)}</title>')
      ..writeln('<style>')
      ..writeln(
          'body{margin:0;padding:18px;background:#060B19;color:$textHex;font-family:$fontCss;line-height:${note.lineSpacing};text-align:${note.textAlign};}')
      ..writeln(
          '.slide{background:$bgHex;border:1px solid rgba(56,189,248,0.35);border-radius:18px;padding:24px;margin-bottom:20px;box-shadow:0 10px 28px rgba(0,0,0,0.45);}')
      ..writeln(
          '.badge{display:inline-block;font-size:11px;font-weight:700;color:#38BDF8;background:rgba(56,189,248,0.14);padding:3px 10px;border-radius:10px;margin-bottom:10px;}')
      ..writeln('h1{margin:0 0 12px 0;font-size:24px;}')
      ..writeln('h2{margin:14px 0 8px 0;font-size:18px;color:#38BDF8;}')
      ..writeln(
          'table{width:100%;border-collapse:collapse;margin:12px 0;font-size:13px;}')
      ..writeln(
          'th,td{border:1px solid rgba(148,163,184,0.35);padding:8px 10px;text-align:left;}')
      ..writeln('th{background:rgba(13,110,253,0.22);}')
      ..writeln('</style></head><body>');

    for (int i = 0; i < slides.length; i++) {
      buffer.writeln('<div class="slide">');
      if (slides.length > 1 || note.docType == 'Presentation') {
        buffer.writeln(
            '<div class="badge">Slide ${i + 1} of ${slides.length}</div>');
      }
      if (i == 0) {
        buffer.writeln('<h1>${_escapeHtml(note.title)}</h1>');
      }
      buffer.writeln(_markdownLikeToHtml(slides[i].trim()));
      buffer.writeln('</div>');
    }

    buffer.writeln('</body></html>');
    return buffer.toString();
  }

  static String _escapeHtml(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  static String _markdownLikeToHtml(String raw) {
    final lines = raw.split('\n');
    final out = StringBuffer();
    bool inTable = false;

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.startsWith('|') && trimmed.endsWith('|')) {
        if (!inTable) {
          out.writeln('<table>');
          inTable = true;
        }
        if (trimmed.replaceAll(RegExp(r'[\|\-\s:]'), '').isEmpty) {
          continue;
        }
        final cells = trimmed
            .substring(1, trimmed.length - 1)
            .split('|')
            .map((c) => _escapeHtml(c.trim()))
            .toList();
        out.writeln('<tr>${cells.map((c) => '<td>$c</td>').join()}</tr>');
        continue;
      } else if (inTable) {
        out.writeln('</table>');
        inTable = false;
      }

      if (trimmed.startsWith('# ')) {
        out.writeln('<h1>${_escapeHtml(trimmed.substring(2))}</h1>');
      } else if (trimmed.startsWith('## ')) {
        out.writeln('<h2>${_escapeHtml(trimmed.substring(3))}</h2>');
      } else if (trimmed.startsWith('• ') || trimmed.startsWith('- ')) {
        out.writeln('<div>• ${_escapeHtml(trimmed.substring(2))}</div>');
      } else if (trimmed.isEmpty) {
        out.writeln('<br>');
      } else {
        out.writeln('<div>${_escapeHtml(line)}</div>');
      }
    }
    if (inTable) out.writeln('</table>');
    return out.toString();
  }

  Future<void> _openFullScreenNote({AirLinkNote? existing}) async {
    if (existing != null) {
      final ok = await _verifyLockIfNeeded(existing);
      if (!ok || !mounted) return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _FullScreenStudioEditorPage(
          existingNote: existing,
          nextAutoNumber: _notes.length + 1,
          onAutoSave: _upsertNote,
          onDelete: _deleteNoteById,
          onSendToPeer: _sendNoteToConnectedPeer,
          onPreviewNote: _launchRichPreview,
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
            'Connect to a device on Radar or QR first to send offline!',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Color(0xFF1E293B),
        ),
      );
      return;
    }

    final safeName = note.title
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_')
        .toLowerCase();
    final htmlDoc = _renderAsHtmlDocument(note);
    final payload =
        '::AIRLINK_FILE::${safeName.isEmpty ? 'presentation' : safeName}.html::$htmlDoc';
    await _p2p.sendChatMessage(payload);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Sent "${note.title}" file to ${_p2p.connectedPeerName ?? 'Peer'}',
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF1E293B),
      ),
    );
  }

  Future<void> _launchRichPreview(AirLinkNote note) async {
    final ok = await _verifyLockIfNeeded(note);
    if (!ok || !mounted) return;
    final safeName = note.title.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    final fileName = '${safeName.isEmpty ? 'airlink_slide' : safeName}.html';
    final tempFile = File('${Directory.systemTemp.path}/$fileName');
    await tempFile.writeAsString(_renderAsHtmlDocument(note));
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

  IconData _iconForDocType(String docType) {
    switch (docType) {
      case 'Presentation':
        return Icons.slideshow_rounded;
      case 'Sheet':
        return Icons.table_chart_rounded;
      default:
        return Icons.description_rounded;
    }
  }

  Color _colorForDocType(String docType) {
    switch (docType) {
      case 'Presentation':
        return const Color(0xFFF59E0B);
      case 'Sheet':
        return AppTheme.statusGreen;
      default:
        return const Color(0xFF38BDF8);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [..._notes]..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        if (a.isFavorite != b.isFavorite) return a.isFavorite ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });

    final filtered = sorted.where((n) {
      if (_selectedFilter == 'Favourites' && !n.isFavorite) return false;
      if (_selectedFilter == 'Presentations' && n.docType != 'Presentation') {
        return false;
      }
      if (_selectedFilter == 'Sheets' && n.docType != 'Sheet') return false;
      if (_selectedFilter == 'Notes' && n.docType != 'Note') return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        return n.title.toLowerCase().contains(q) ||
            n.content.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AirLinkTopBar(
        title: 'AirLink Notes',
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: IconButton(
              tooltip: 'New Note / Presentation / Sheet',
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
          'Create File',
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
                      hintText: 'Search saved notes, slides, sheets...',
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

          // File Type Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                'All Files',
                'Favourites',
                'Notes',
                'Presentations',
                'Sheets',
              ].map((tab) {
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
          ),
          const SizedBox(height: 6),
          const Padding(
            padding: EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              'Tip: Press & hold any project for 2 sec to Favourite, Pin, Lock, Share or Delete',
              style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted),
            ),
          ),

          // Saved File Cards List
          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              decoration: AppTheme.cardDecoration(radius: 18),
              child: Column(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0x1F0D6EFD),
                      border: Border.all(
                          color: AppTheme.brandBlue.withValues(alpha: 0.4)),
                    ),
                    child: const Icon(Icons.post_add_rounded,
                        color: Color(0xFF38BDF8), size: 30),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No Saved Files Yet',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tap + to create rich Notes, PowerPoint-style Slides, or Excel-style Sheets with auto-title, auto-save & long-press options.',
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
                      'Create New File',
                      style:
                          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            )
          else
            ...filtered.map((note) {
              final badgeColor = _colorForDocType(note.docType);
              return _HoldableProjectCard(
                onTap: () => _openFullScreenNote(existing: note),
                onHoldTrigger: () => _showProjectLongPressMenu(note),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceDark,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: note.isPinned
                          ? const Color(0xFF38BDF8).withValues(alpha: 0.5)
                          : (note.isFavorite
                              ? const Color(0xFFFBBF24).withValues(alpha: 0.45)
                              : AppTheme.cardBorder),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: badgeColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              _iconForDocType(note.docType),
                              size: 18,
                              color: badgeColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (note.isPinned)
                                      const Padding(
                                        padding: EdgeInsets.only(right: 4),
                                        child: Icon(Icons.push_pin_rounded,
                                            size: 13,
                                            color: Color(0xFF38BDF8)),
                                      ),
                                    if (note.isFavorite)
                                      const Padding(
                                        padding: EdgeInsets.only(right: 4),
                                        child: Icon(Icons.star_rounded,
                                            size: 14,
                                            color: Color(0xFFFBBF24)),
                                      ),
                                    if (note.isLocked)
                                      const Padding(
                                        padding: EdgeInsets.only(right: 4),
                                        child: Icon(Icons.lock_rounded,
                                            size: 13,
                                            color: Color(0xFFA855F7)),
                                      ),
                                    Expanded(
                                      child: Text(
                                        note.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${note.docType} File • ${_formatDate(note.updatedAt)}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: badgeColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              note.docType.toUpperCase(),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: badgeColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        note.isLocked
                            ? '🔒 Locked project — Tap or press & hold to unlock'
                            : (note.content.isEmpty
                                ? 'Tap to open & edit file...'
                                : note.content),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: note.isLocked
                              ? const Color(0xFFC084FC)
                              : Color(note.textColorValue)
                                  .withValues(alpha: 0.85),
                          fontFamily: note.fontFamily == 'mono'
                              ? 'monospace'
                              : (note.fontFamily == 'serif' ? 'serif' : null),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

/// Triggers the action pop-up when pressed & held for ~2 seconds
class _HoldableProjectCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback onHoldTrigger;

  const _HoldableProjectCard({
    required this.child,
    required this.onTap,
    required this.onHoldTrigger,
  });

  @override
  State<_HoldableProjectCard> createState() => _HoldableProjectCardState();
}

class _HoldableProjectCardState extends State<_HoldableProjectCard> {
  Timer? _holdTimer;
  bool _triggered = false;

  void _startHold() {
    _triggered = false;
    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(seconds: 2), () {
      _triggered = true;
      widget.onHoldTrigger();
    });
  }

  void _cancelHold() {
    _holdTimer?.cancel();
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _startHold(),
      onTapUp: (_) {
        _cancelHold();
        if (!_triggered) {
          widget.onTap();
        }
      },
      onTapCancel: _cancelHold,
      child: widget.child,
    );
  }
}

class _FullScreenStudioEditorPage extends StatefulWidget {
  final AirLinkNote? existingNote;
  final int nextAutoNumber;
  final Future<void> Function(AirLinkNote note) onAutoSave;
  final Future<void> Function(String id) onDelete;
  final Future<void> Function(AirLinkNote note) onSendToPeer;
  final Future<void> Function(AirLinkNote note) onPreviewNote;

  const _FullScreenStudioEditorPage({
    this.existingNote,
    required this.nextAutoNumber,
    required this.onAutoSave,
    required this.onDelete,
    required this.onSendToPeer,
    required this.onPreviewNote,
  });

  @override
  State<_FullScreenStudioEditorPage> createState() =>
      _FullScreenStudioEditorPageState();
}

class _FullScreenStudioEditorPageState
    extends State<_FullScreenStudioEditorPage> {
  late final String _noteId;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;
  late String _docType;
  late String _fontFamily;
  late int _textColorValue;
  late int _bgColorValue;
  late double _lineSpacing;
  late String _textAlign;
  late bool _isPinned;
  late bool _isFavorite;
  late String _lockPin;
  Timer? _debounce;
  String _saveStatus = 'Auto-save active';

  static const List<int> _paletteColors = [
    0xFFF8FAFC,
    0xFF38BDF8,
    0xFFFBBF24,
    0xFF4ADE80,
    0xFFF87171,
    0xFFC084FC,
  ];

  static const List<int> _canvasColors = [
    0xFF0F172A,
    0xFF060B19,
    0xFF172554,
    0xFF1E1B4B,
    0xFF064E3B,
  ];

  @override
  void initState() {
    super.initState();
    _noteId = widget.existingNote?.id ??
        DateTime.now().millisecondsSinceEpoch.toString();
    _titleCtrl =
        TextEditingController(text: widget.existingNote?.title ?? '');
    _contentCtrl =
        TextEditingController(text: widget.existingNote?.content ?? '');
    _docType = widget.existingNote?.docType ?? 'Note';
    _fontFamily = widget.existingNote?.fontFamily ?? 'sans';
    _textColorValue = widget.existingNote?.textColorValue ?? 0xFFF8FAFC;
    _bgColorValue = widget.existingNote?.bgColorValue ?? 0xFF0F172A;
    _lineSpacing = widget.existingNote?.lineSpacing ?? 1.5;
    _textAlign = widget.existingNote?.textAlign ?? 'left';
    _isPinned = widget.existingNote?.isPinned ?? false;
    _isFavorite = widget.existingNote?.isFavorite ?? false;
    _lockPin = widget.existingNote?.lockPin ?? '';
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
        lower.contains('<style');
  }

  String _autoGenerateTitle() {
    final manual = _titleCtrl.text.trim();
    if (manual.isNotEmpty) return manual;

    final firstNonEmptyLine = _contentCtrl.text
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'^[#\-\*\|\s]+'), '').trim())
        .firstWhere((l) => l.isNotEmpty, orElse: () => '');

    if (firstNonEmptyLine.isNotEmpty) {
      return firstNonEmptyLine.length <= 34
          ? firstNonEmptyLine
          : '${firstNonEmptyLine.substring(0, 34)}...';
    }
    return '$_docType #${widget.nextAutoNumber}';
  }

  AirLinkNote _buildCurrentNote() {
    final body = _contentCtrl.text;
    return AirLinkNote(
      id: _noteId,
      title: _autoGenerateTitle(),
      content: body,
      docType: _docType,
      fontFamily: _fontFamily,
      textColorValue: _textColorValue,
      bgColorValue: _bgColorValue,
      lineSpacing: _lineSpacing,
      textAlign: _textAlign,
      isPinned: _isPinned,
      isFavorite: _isFavorite,
      lockPin: _lockPin,
      isHtmlCode: _looksLikeHtml(body),
      updatedAt: DateTime.now(),
    );
  }

  void _scheduleAutoSave() {
    if (_titleCtrl.text.trim().isEmpty && _contentCtrl.text.trim().isEmpty) {
      return;
    }
    setState(() => _saveStatus = 'Saving file...');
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
      setState(() => _saveStatus = 'Saved as "${note.title}" ✓');
    }
  }

  void _insertSnippet(String snippet) {
    final text = _contentCtrl.text;
    final sel = _contentCtrl.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final updated = text.replaceRange(start, end, snippet);
    _contentCtrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + snippet.length),
    );
    _scheduleAutoSave();
  }

  TextAlign _resolveTextAlign() {
    switch (_textAlign) {
      case 'center':
        return TextAlign.center;
      case 'right':
        return TextAlign.right;
      default:
        return TextAlign.left;
    }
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
              Text(
                '$_docType Studio',
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              Text(
                _saveStatus,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.statusGreen,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Present / Preview File',
              onPressed: () async {
                await _commitSaveNow();
                await widget.onPreviewNote(_buildCurrentNote());
              },
              icon: const Icon(Icons.play_circle_fill_rounded,
                  color: Color(0xFF38BDF8), size: 24),
            ),
            IconButton(
              tooltip: _isFavorite ? 'Remove Favourite' : 'Add Favourite',
              onPressed: () async {
                setState(() => _isFavorite = !_isFavorite);
                await _commitSaveNow();
              },
              icon: Icon(
                _isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                color: _isFavorite
                    ? const Color(0xFFFBBF24)
                    : AppTheme.textSecondary,
                size: 21,
              ),
            ),
            IconButton(
              tooltip: 'Send File Offline to Peer',
              onPressed: () async {
                await _commitSaveNow();
                await widget.onSendToPeer(_buildCurrentNote());
              },
              icon: const Icon(Icons.send_rounded,
                  color: AppTheme.statusGreen, size: 20),
            ),
            if (widget.existingNote != null)
              IconButton(
                tooltip: 'Delete File',
                onPressed: () async {
                  await widget.onDelete(_noteId);
                  if (context.mounted) Navigator.pop(context);
                },
                icon: const Icon(Icons.delete_outline_rounded,
                    color: Color(0xFFF87171), size: 20),
              ),
          ],
        ),
        body: Column(
          children: [
            // Mode Switcher Bar (Note / Presentation / Sheet)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              color: AppTheme.surfaceDark,
              child: Row(
                children: ['Note', 'Presentation', 'Sheet'].map((mode) {
                  final active = _docType == mode;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _docType = mode);
                        if (mode == 'Sheet' &&
                            !_contentCtrl.text.contains('|')) {
                          _insertSnippet(
                              '| Column A | Column B | Column C |\n| --- | --- | --- |\n| Item 1 | Value 1 | Notes |\n| Item 2 | Value 2 | Notes |\n');
                        } else if (mode == 'Presentation' &&
                            _contentCtrl.text.trim().isEmpty) {
                          _insertSnippet(
                              '# Slide 1 Heading\n• Key point 1\n• Key point 2\n\n--- SLIDE ---\n# Slide 2 Heading\n• Summary & Next Steps\n');
                        } else {
                          _scheduleAutoSave();
                        }
                      },
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          color: active
                              ? AppTheme.brandBlue
                              : AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          mode,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color:
                                active ? Colors.white : AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            // Rich Formatting Toolbar
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: const BoxDecoration(
                color: AppTheme.surfaceElevated,
                border: Border(
                  top: BorderSide(color: AppTheme.cardBorder),
                  bottom: BorderSide(color: AppTheme.cardBorder),
                ),
              ),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _ToolChip(
                    label: 'H1 Title',
                    onTap: () => _insertSnippet('\n# '),
                  ),
                  _ToolChip(
                    label: 'H2 Sub',
                    onTap: () => _insertSnippet('\n## '),
                  ),
                  _ToolChip(
                    label: '• List',
                    onTap: () => _insertSnippet('\n• '),
                  ),
                  _ToolChip(
                    label: '+ Slide',
                    onTap: () => _insertSnippet('\n\n--- SLIDE ---\n# '),
                  ),
                  _ToolChip(
                    label: '+ Table',
                    onTap: () => _insertSnippet(
                        '\n| Col 1 | Col 2 | Col 3 |\n| --- | --- | --- |\n| Data | Data | Data |\n'),
                  ),
                  _ToolChip(
                    label: 'Font: ${_fontFamily.toUpperCase()}',
                    onTap: () {
                      setState(() {
                        _fontFamily = _fontFamily == 'sans'
                            ? 'serif'
                            : (_fontFamily == 'serif' ? 'mono' : 'sans');
                      });
                      _scheduleAutoSave();
                    },
                  ),
                  _ToolChip(
                    label: 'Space: ${_lineSpacing}x',
                    onTap: () {
                      setState(() {
                        _lineSpacing = _lineSpacing == 1.2
                            ? 1.5
                            : (_lineSpacing == 1.5 ? 2.0 : 1.2);
                      });
                      _scheduleAutoSave();
                    },
                  ),
                  IconButton(
                    tooltip: 'Text Alignment',
                    onPressed: () {
                      setState(() {
                        _textAlign = _textAlign == 'left'
                            ? 'center'
                            : (_textAlign == 'center' ? 'right' : 'left');
                      });
                      _scheduleAutoSave();
                    },
                    icon: Icon(
                      _textAlign == 'center'
                          ? Icons.format_align_center_rounded
                          : (_textAlign == 'right'
                              ? Icons.format_align_right_rounded
                              : Icons.format_align_left_rounded),
                      size: 19,
                      color: Colors.white,
                    ),
                  ),
                  ..._paletteColors.map((c) {
                    final selected = _textColorValue == c;
                    return GestureDetector(
                      onTap: () {
                        setState(() => _textColorValue = c);
                        _scheduleAutoSave();
                      },
                      child: Container(
                        width: 22,
                        height: 22,
                        margin: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 13),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(c),
                          border: Border.all(
                            color: selected ? Colors.white : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                    );
                  }),
                  _ToolChip(
                    label: 'Page BG',
                    onTap: () {
                      final idx = _canvasColors.indexOf(_bgColorValue);
                      setState(() {
                        _bgColorValue =
                            _canvasColors[(idx + 1) % _canvasColors.length];
                      });
                      _scheduleAutoSave();
                    },
                  ),
                ],
              ),
            ),

            // Full-Screen Editable Document / Slide Canvas
            Expanded(
              child: Container(
                margin: const EdgeInsets.all(14),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: BoxDecoration(
                  color: Color(_bgColorValue),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: Column(
                  children: [
                    TextField(
                      controller: _titleCtrl,
                      onChanged: (_) => _scheduleAutoSave(),
                      textAlign: _resolveTextAlign(),
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: Color(_textColorValue),
                        fontFamily: _fontFamily == 'mono'
                            ? 'monospace'
                            : (_fontFamily == 'serif' ? 'serif' : null),
                      ),
                      decoration: const InputDecoration(
                        hintText: 'File Title (Auto-generates if left blank)...',
                        hintStyle: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMuted,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                    const Divider(color: AppTheme.cardBorder, height: 14),
                    Expanded(
                      child: TextField(
                        controller: _contentCtrl,
                        onChanged: (_) => _scheduleAutoSave(),
                        maxLines: null,
                        expands: true,
                        textAlign: _resolveTextAlign(),
                        textAlignVertical: TextAlignVertical.top,
                        style: TextStyle(
                          fontSize: 15,
                          height: _lineSpacing,
                          color: Color(_textColorValue),
                          fontFamily: _fontFamily == 'mono'
                              ? 'monospace'
                              : (_fontFamily == 'serif' ? 'serif' : null),
                        ),
                        decoration: const InputDecoration(
                          hintText:
                              'Write your Note, Presentation Slides, or Excel Table here...\nUse the toolbar above for H1/H2 Titles, Fonts, Colors, Spacing, Slides & Tables.',
                          hintStyle: TextStyle(
                            fontSize: 13.5,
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
          ],
        ),
      ),
    );
  }
}

class _ToolChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _ToolChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: AppTheme.surfaceDark,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppTheme.cardBorder),
          ),
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}