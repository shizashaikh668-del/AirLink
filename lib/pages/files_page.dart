import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../components/live_html_preview_page.dart';
import '../core/app_theme.dart';
import '../services/offline/p2p_service.dart';

class AirLinkNote {
  final String id;
  final String title;
  final String content;
  final String docType; // 'Note', 'Presentation', 'Sheet'
  final String tag; // 'General', 'Study', 'Work', 'Personal', 'Code'
  final String fontFamily; // 'sans', 'serif', 'mono'
  final int textColorValue;
  final int bgColorValue;
  final double lineSpacing;
  final String textAlign; // 'left', 'center', 'right'
  final List<dynamic> sheetRows;
  final List<dynamic> slides;
  final bool isPinned;
  final bool isFavorite;
  final String lockPin;
  final bool isHtmlCode;
  final String drawingJson;
  final DateTime updatedAt;

  AirLinkNote({
    required this.id,
    required this.title,
    required this.content,
    this.docType = 'Note',
    this.tag = 'General',
    this.fontFamily = 'sans',
    this.textColorValue = 0xFFF8FAFC,
    this.bgColorValue = 0xFF000000,
    this.lineSpacing = 1.5,
    this.textAlign = 'left',
    this.sheetRows = const [
      ['Item', 'Qty / Date', 'Amount'],
      ['Item 1', '1', '0'],
      ['Item 2', '1', '0'],
    ],
    this.slides = const [
      {'title': 'Slide 1 Title', 'body': '• Key point 1\n• Key point 2'},
    ],
    this.isPinned = false,
    this.isFavorite = false,
    this.lockPin = '',
    this.isHtmlCode = false,
    this.drawingJson = '',
    required this.updatedAt,
  });

  bool get isLocked => lockPin.isNotEmpty;

  AirLinkNote copyWith({
    String? title,
    String? content,
    String? docType,
    String? tag,
    String? fontFamily,
    int? textColorValue,
    int? bgColorValue,
    double? lineSpacing,
    String? textAlign,
    List<dynamic>? sheetRows,
    List<dynamic>? slides,
    bool? isPinned,
    bool? isFavorite,
    String? lockPin,
    bool? isHtmlCode,
    String? drawingJson,
    DateTime? updatedAt,
  }) {
    return AirLinkNote(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      docType: docType ?? this.docType,
      tag: tag ?? this.tag,
      fontFamily: fontFamily ?? this.fontFamily,
      textColorValue: textColorValue ?? this.textColorValue,
      bgColorValue: bgColorValue ?? this.bgColorValue,
      lineSpacing: lineSpacing ?? this.lineSpacing,
      textAlign: textAlign ?? this.textAlign,
      sheetRows: sheetRows ?? this.sheetRows,
      slides: slides ?? this.slides,
      isPinned: isPinned ?? this.isPinned,
      isFavorite: isFavorite ?? this.isFavorite,
      lockPin: lockPin ?? this.lockPin,
      isHtmlCode: isHtmlCode ?? this.isHtmlCode,
      drawingJson: drawingJson ?? this.drawingJson,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'docType': docType,
        'tag': tag,
        'fontFamily': fontFamily,
        'textColorValue': textColorValue,
        'bgColorValue': bgColorValue,
        'lineSpacing': lineSpacing,
        'textAlign': textAlign,
        'sheetRows': sheetRows,
        'slides': slides,
        'isPinned': isPinned,
        'isFavorite': isFavorite,
        'lockPin': lockPin,
        'isHtmlCode': isHtmlCode,
        'drawingJson': drawingJson,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory AirLinkNote.fromJson(Map<String, dynamic> json) {
    final rawRows = json['sheetRows'] as List<dynamic>?;
    final parsedRows = rawRows != null
        ? rawRows
            .map((r) => (r as List<dynamic>).map((c) => c.toString()).toList())
            .toList()
        : [
            ['Item', 'Qty / Date', 'Amount'],
            ['Item 1', '1', '0'],
            ['Item 2', '1', '0'],
          ];

    final rawSlides = json['slides'] as List<dynamic>?;
    final parsedSlides = rawSlides != null
        ? rawSlides
            .map((s) => Map<String, String>.from(s as Map))
            .toList()
        : [
            {
              'title': json['title'] as String? ?? 'Slide 1',
              'body': json['content'] as String? ?? '',
            }
          ];

    return AirLinkNote(
      id: json['id'] as String? ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? 'Title',
      content: json['content'] as String? ?? '',
      docType: json['docType'] as String? ?? 'Note',
      tag: json['tag'] as String? ?? 'General',
      fontFamily: json['fontFamily'] as String? ?? 'sans',
      textColorValue: json['textColorValue'] as int? ?? 0xFFF8FAFC,
      bgColorValue: json['bgColorValue'] as int? ?? 0xFF000000,
      lineSpacing: (json['lineSpacing'] as num?)?.toDouble() ?? 1.5,
      textAlign: json['textAlign'] as String? ?? 'left',
      sheetRows: parsedRows,
      slides: parsedSlides,
      isPinned: json['isPinned'] as bool? ?? false,
      isFavorite: json['isFavorite'] as bool? ?? false,
      lockPin: json['lockPin'] as String? ?? '',
      isHtmlCode: json['isHtmlCode'] as bool? ?? false,
      drawingJson: json['drawingJson'] as String? ?? '',
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  String thumbnailPreviewText() {
    if (docType == 'Sheet') {
      return sheetRows
          .take(5)
          .map((r) => (r as List<dynamic>).join(' | '))
          .join('\n');
    }
    if (docType == 'Presentation') {
      final first = slides.isNotEmpty ? (slides.first as Map) : {};
      return '${first['title'] ?? ''}\n${first['body'] ?? ''}';
    }
    return content;
  }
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

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final P2PService _p2p = P2PService.instance;
  final TextEditingController _searchCtrl = TextEditingController();

  List<AirLinkNote> _notes = [];
  String _searchQuery = '';
  bool _isSearchExpanded = false;
  String _selectedFolder = 'All Notes';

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
        _isSearchExpanded = false;
        _selectedFolder = 'All Notes';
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
      final file = File('${dir.path}/$base.html');
      await file.writeAsString(_renderAsHtmlDocument(note));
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
        backgroundColor: const Color(0xFF161618),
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
                const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
            filled: true,
            fillColor: const Color(0xFF222226),
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel',
                style: TextStyle(color: Color(0xFF9CA3AF))),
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
          backgroundColor: const Color(0xFF1F2937),
        ),
      );
      return;
    }

    final pinCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161618),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Set 4-Digit Note Lock',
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
                const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
            filled: true,
            fillColor: const Color(0xFF222226),
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel',
                style: TextStyle(color: Color(0xFF9CA3AF))),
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
                  backgroundColor: const Color(0xFF1F2937),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.brandBlue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Lock Note'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportAsPdf(AirLinkNote note) async {
    final html = _renderAsHtmlDocument(note, forPrintPdf: true);
    try {
      await _shareChannel.invokeMethod('exportPdf', {
        'html': html,
        'title': note.title,
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PDF print service unavailable on this device',
              style: TextStyle(color: Colors.white)),
          backgroundColor: Color(0xFF1F2937),
        ),
      );
    }
  }

  Future<void> _shareToExternalApps(AirLinkNote note) async {
    final exported = await _writeNoteToExportFile(note);
    final plainSummary = note.docType == 'Sheet'
        ? note.sheetRows.map((r) => (r as List<dynamic>).join(' | ')).join('\n')
        : (note.docType == 'Presentation'
            ? note.slides
                .map((s) => '${(s as Map)['title']}\n${s['body']}')
                .join('\n\n---\n\n')
            : note.content);
    final shareText = '${note.title}\n\n$plainSummary';
    try {
      await _shareChannel.invokeMethod('shareProject', {
        'filePath': exported?.path ?? '',
        'text': shareText,
        'title': note.title,
      });
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: shareText));
    }
  }

  Future<void> _showProjectLongPressMenu(AirLinkNote note) async {
    HapticFeedback.heavyImpact();
    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161618),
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
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFF3F3F46),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      _iconForDocType(note.docType),
                      color: const Color(0xFFE4E4E7),
                      size: 22,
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
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            '${note.docType} • ${note.tag}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(color: Color(0xFF27272A), height: 20),
                ListTile(
                  dense: true,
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
                ListTile(
                  dense: true,
                  leading: Icon(
                    note.isPinned
                        ? Icons.push_pin_rounded
                        : Icons.push_pin_outlined,
                    color: const Color(0xFF38BDF8),
                  ),
                  title: Text(
                    note.isPinned ? 'Unpin Note' : 'Pin Note to Top',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _upsertNote(note.copyWith(isPinned: !note.isPinned));
                  },
                ),
                ListTile(
                  dense: true,
                  leading: Icon(
                    note.isLocked
                        ? Icons.lock_open_rounded
                        : Icons.lock_rounded,
                    color: const Color(0xFFA855F7),
                  ),
                  title: Text(
                    note.isLocked ? 'Unlock / Remove Lock' : 'Lock with PIN',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _configureProjectLock(note);
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.picture_as_pdf_rounded,
                    color: Color(0xFFFB7185),
                  ),
                  title: const Text(
                    'Save as PDF',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final ok = await _verifyLockIfNeeded(note);
                    if (!ok) return;
                    await _exportAsPdf(note);
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.share_rounded,
                    color: AppTheme.statusGreen,
                  ),
                  title: const Text(
                    'Share (WhatsApp, Telegram & More)',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final ok = await _verifyLockIfNeeded(note);
                    if (!ok) return;
                    await _shareToExternalApps(note);
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: Color(0xFFF87171),
                  ),
                  title: const Text(
                    'Delete',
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

  static String _renderAsHtmlDocument(AirLinkNote note,
      {bool forPrintPdf = false}) {
    if (!forPrintPdf &&
        note.isHtmlCode &&
        (note.content.toLowerCase().contains('<html') ||
            note.content.toLowerCase().contains('<!doctype'))) {
      return note.content;
    }

    final textHex = forPrintPdf
        ? '#0F172A'
        : '#${(note.textColorValue & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final bgHex = forPrintPdf ? '#FFFFFF' : '#111113';
    final pageBg = forPrintPdf ? '#FFFFFF' : '#000000';
    final fontCss = note.fontFamily == 'serif'
        ? 'Georgia, "Times New Roman", serif'
        : (note.fontFamily == 'mono'
            ? '"Courier New", monospace'
            : 'system-ui, -apple-system, Roboto, sans-serif');

    final buffer = StringBuffer()
      ..writeln('<!DOCTYPE html><html><head><meta charset="utf-8">')
      ..writeln(
          '<meta name="viewport" content="width=device-width, initial-scale=1">')
      ..writeln('<title>${_escapeHtml(note.title)}</title>')
      ..writeln('<style>')
      ..writeln(
          'body{margin:0;padding:18px;background:$pageBg;color:$textHex;font-family:$fontCss;line-height:${note.lineSpacing};text-align:${note.textAlign};}')
      ..writeln(
          '.card{background:$bgHex;border:1px solid rgba(255,255,255,0.12);border-radius:16px;padding:22px;margin-bottom:18px;}')
      ..writeln('h1{margin:0 0 12px 0;font-size:23px;}')
      ..writeln('h2{margin:12px 0 8px 0;font-size:18px;}')
      ..writeln(
          'table{width:100%;border-collapse:collapse;margin:12px 0;font-size:13px;}')
      ..writeln(
          'th,td{border:1px solid rgba(148,163,184,0.45);padding:9px 10px;text-align:left;}')
      ..writeln('th{background:rgba(255,255,255,0.08);font-weight:700;}')
      ..writeln('</style></head><body>');

    if (note.docType == 'Sheet') {
      buffer.writeln('<div class="card">');
      buffer.writeln('<h1>${_escapeHtml(note.title)}</h1>');
      buffer.writeln('<table>');
      for (int r = 0; r < note.sheetRows.length; r++) {
        final row = note.sheetRows[r] as List<dynamic>;
        final tag = r == 0 ? 'th' : 'td';
        buffer.writeln(
            '<tr>${row.map((c) => '<$tag>${_escapeHtml(c.toString())}</$tag>').join()}</tr>');
      }
      buffer.writeln('</table></div>');
    } else if (note.docType == 'Presentation') {
      for (int i = 0; i < note.slides.length; i++) {
        final s = note.slides[i] as Map<dynamic, dynamic>;
        buffer.writeln('<div class="card">');
        buffer.writeln(
            '<h1>${_escapeHtml((s['title'] ?? 'Slide ${i + 1}').toString())}</h1>');
        buffer.writeln(_markdownLikeToHtml((s['body'] ?? '').toString()));
        buffer.writeln('</div>');
      }
    } else {
      buffer.writeln('<div class="card">');
      buffer.writeln('<h1>${_escapeHtml(note.title)}</h1>');
      buffer.writeln(_markdownLikeToHtml(note.content));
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
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.startsWith('# ')) {
        out.writeln('<h1>${_escapeHtml(trimmed.substring(2))}</h1>');
      } else if (trimmed.startsWith('## ')) {
        out.writeln('<h2>${_escapeHtml(trimmed.substring(3))}</h2>');
      } else if (trimmed.startsWith('[x] ') || trimmed.startsWith('[X] ')) {
        out.writeln(
            '<div style="text-decoration:line-through;opacity:0.7;">☑ ${_escapeHtml(trimmed.substring(4))}</div>');
      } else if (trimmed.startsWith('[ ] ')) {
        out.writeln('<div>☐ ${_escapeHtml(trimmed.substring(4))}</div>');
      } else if (trimmed.startsWith('• ') || trimmed.startsWith('- ')) {
        out.writeln('<div>• ${_escapeHtml(trimmed.substring(2))}</div>');
      } else if (trimmed.isEmpty) {
        out.writeln('<br>');
      } else {
        out.writeln('<div>${_escapeHtml(line)}</div>');
      }
    }
    return out.toString();
  }

  Future<void> _showTemplateChooserAndOpen() async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161618),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final templates = [
          _TemplateChoice(
            title: 'Blank Note',
            subtitle: 'Samsung Notes clean dark canvas with pen & text tools',
            icon: Icons.edit_note_rounded,
            color: Colors.white,
            builder: () => null,
          ),
          _TemplateChoice(
            title: 'PowerPoint Slide Deck',
            subtitle: 'Multi-slide presentation with slide thumbnails & player',
            icon: Icons.slideshow_rounded,
            color: const Color(0xFFF59E0B),
            builder: () => AirLinkNote(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              title: 'Presentation #${_notes.length + 1}',
              content: '',
              docType: 'Presentation',
              tag: 'Work',
              slides: const [
                {
                  'title': 'Project Overview',
                  'body': '• Objective & Vision\n• Key Milestones\n• Outcome',
                },
                {
                  'title': 'Action Plan',
                  'body': '• Step 1: Research\n• Step 2: Execution',
                },
              ],
              updatedAt: DateTime.now(),
            ),
          ),
          _TemplateChoice(
            title: 'Excel Hisab / Expense Sheet',
            subtitle: 'Interactive spreadsheet grid with +Row, +Col & Auto-Sum',
            icon: Icons.table_chart_rounded,
            color: AppTheme.statusGreen,
            builder: () => AirLinkNote(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              title: 'Expense Sheet #${_notes.length + 1}',
              content: '',
              docType: 'Sheet',
              tag: 'Personal',
              sheetRows: const [
                ['Item', 'Date', 'Amount'],
                ['Books & Notes', 'Today', '450'],
                ['Travel', 'Today', '120'],
              ],
              updatedAt: DateTime.now(),
            ),
          ),
          _TemplateChoice(
            title: 'College / Exam Study Notes',
            subtitle: 'Structured study template with key definitions & checklist',
            icon: Icons.school_rounded,
            color: const Color(0xFFC084FC),
            builder: () => AirLinkNote(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              title: 'Study Notes #${_notes.length + 1}',
              docType: 'Note',
              tag: 'Study',
              content:
                  '# Chapter / Topic Name\n\n## Key Definitions\n• Definition 1:\n• Definition 2:\n\n## Revision Checklist\n[ ] Read chapter summary\n[ ] Solve previous year questions',
              updatedAt: DateTime.now(),
            ),
          ),
        ];

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFF3F3F46),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Create New Document',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                ...templates.map((t) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F1F23),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      leading: Icon(t.icon, color: t.color, size: 24),
                      title: Text(
                        t.title,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      subtitle: Text(
                        t.subtitle,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF9CA3AF),
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _openFullScreenNote(existing: t.builder());
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openFullScreenNote({AirLinkNote? existing}) async {
    if (existing != null) {
      final ok = await _verifyLockIfNeeded(existing);
      if (!ok || !mounted) return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _SamsungStyleNoteEditorPage(
          existingNote: existing,
          nextAutoNumber: _notes.length + 1,
          onAutoSave: _upsertNote,
          onDelete: _deleteNoteById,
          onSendToPeer: _sendNoteToConnectedPeer,
          onPreviewNote: _launchRichPreview,
          onExportPdf: _exportAsPdf,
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
          backgroundColor: Color(0xFF1F2937),
        ),
      );
      return;
    }

    final safeName = note.title
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_')
        .toLowerCase();
    final htmlDoc = _renderAsHtmlDocument(note);
    final payload =
        '::AIRLINK_FILE::${safeName.isEmpty ? 'note' : safeName}.html::$htmlDoc';
    await _p2p.sendChatMessage(payload);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Sent "${note.title}" to ${_p2p.connectedPeerName ?? 'Peer'}',
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF1F2937),
      ),
    );
  }

  Future<void> _launchRichPreview(AirLinkNote note) async {
    final ok = await _verifyLockIfNeeded(note);
    if (!ok || !mounted) return;
    final safeName = note.title.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    final fileName = '${safeName.isEmpty ? 'airlink_note' : safeName}.html';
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

  String _sectionHeaderForDate(DateTime dt) {
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return 'Today';
    }
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return dt.year == now.year
        ? months[dt.month - 1]
        : '${months[dt.month - 1]} ${dt.year}';
  }

  String _itemSubtitleDate(DateTime dt) {
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    }
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${months[dt.month - 1]} ${dt.day}';
  }

  IconData _iconForDocType(String docType) {
    switch (docType) {
      case 'Presentation':
        return Icons.slideshow_rounded;
      case 'Sheet':
        return Icons.table_chart_rounded;
      default:
        return Icons.description_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [..._notes]..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });

    final filtered = sorted.where((n) {
      if (_selectedFolder == 'Favourites' && !n.isFavorite) return false;
      if (_selectedFolder == 'Notes' && n.docType != 'Note') return false;
      if (_selectedFolder == 'Presentations' && n.docType != 'Presentation') {
        return false;
      }
      if (_selectedFolder == 'Sheets' && n.docType != 'Sheet') return false;
      if (_selectedFolder.startsWith('#') &&
          '#${n.tag}' != _selectedFolder) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        return n.title.toLowerCase().contains(q) ||
            n.tag.toLowerCase().contains(q) ||
            n.thumbnailPreviewText().toLowerCase().contains(q);
      }
      return true;
    }).toList();

    // Group notes by Samsung Notes sections ("Today", "Nov", "Oct", "Sep"...)
    final Map<String, List<AirLinkNote>> grouped = {};
    for (final note in filtered) {
      final header =
          note.isPinned ? 'Pinned' : _sectionHeaderForDate(note.updatedAt);
      grouped.putIfAbsent(header, () => []).add(note);
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.black,
      drawer: Drawer(
        backgroundColor: const Color(0xFF121214),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 10),
                child: Text(
                  'Folders',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const Divider(color: Color(0xFF27272A)),
              ...[
                ('All Notes', Icons.folder_outlined, _notes.length),
                (
                  'Favourites',
                  Icons.star_outline_rounded,
                  _notes.where((n) => n.isFavorite).length
                ),
                (
                  'Notes',
                  Icons.description_outlined,
                  _notes.where((n) => n.docType == 'Note').length
                ),
                (
                  'Presentations',
                  Icons.slideshow_outlined,
                  _notes.where((n) => n.docType == 'Presentation').length
                ),
                (
                  'Sheets',
                  Icons.table_chart_outlined,
                  _notes.where((n) => n.docType == 'Sheet').length
                ),
                (
                  '#Study',
                  Icons.label_outline_rounded,
                  _notes.where((n) => n.tag == 'Study').length
                ),
                (
                  '#Work',
                  Icons.label_outline_rounded,
                  _notes.where((n) => n.tag == 'Work').length
                ),
                (
                  '#Personal',
                  Icons.label_outline_rounded,
                  _notes.where((n) => n.tag == 'Personal').length
                ),
                (
                  '#Code',
                  Icons.code_rounded,
                  _notes.where((n) => n.tag == 'Code').length
                ),
              ].map((item) {
                final label = item.$1;
                final icon = item.$2;
                final count = item.$3;
                final active = _selectedFolder == label;
                return ListTile(
                  selected: active,
                  selectedTileColor: const Color(0xFF27272A),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
                  leading: Icon(icon,
                      color: active ? Colors.white : const Color(0xFF9CA3AF)),
                  title: Text(
                    label,
                    style: TextStyle(
                      color: active ? Colors.white : const Color(0xFFD4D4D8),
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  trailing: Text(
                    '$count',
                    style: const TextStyle(
                        color: Color(0xFF71717A), fontSize: 13),
                  ),
                  onTap: () {
                    setState(() => _selectedFolder = label);
                    Navigator.pop(context);
                  },
                );
              }),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.menu_rounded, color: Colors.white, size: 26),
              Positioned(
                right: -1,
                top: -1,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF97316),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
        ),
        title: _isSearchExpanded
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                onChanged: (v) => setState(() => _searchQuery = v),
                style: const TextStyle(color: Colors.white, fontSize: 16),
                decoration: const InputDecoration(
                  hintText: 'Search notes...',
                  hintStyle: TextStyle(color: Color(0xFF71717A)),
                  border: InputBorder.none,
                ),
              )
            : Text(
                _selectedFolder == 'All Notes' ? 'Folders' : _selectedFolder,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: -0.3,
                ),
              ),
        actions: [
          IconButton(
            tooltip: 'Templates / Slides / Sheet',
            onPressed: _showTemplateChooserAndOpen,
            icon: const Icon(Icons.picture_as_pdf_outlined,
                color: Colors.white, size: 23),
          ),
          IconButton(
            tooltip: 'Search',
            onPressed: () {
              setState(() {
                if (_isSearchExpanded) {
                  _searchCtrl.clear();
                  _searchQuery = '';
                }
                _isSearchExpanded = !_isSearchExpanded;
              });
            },
            icon: Icon(
              _isSearchExpanded ? Icons.close_rounded : Icons.search_rounded,
              color: Colors.white,
              size: 25,
            ),
          ),
          PopupMenuButton<String>(
            color: const Color(0xFF1C1C1F),
            icon: const Icon(Icons.more_vert_rounded,
                color: Colors.white, size: 24),
            onSelected: (val) {
              if (val == 'templates') {
                _showTemplateChooserAndOpen();
              } else if (val == 'all') {
                setState(() => _selectedFolder = 'All Notes');
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'templates',
                child: Text('New from Template (Slide / Sheet)',
                    style: TextStyle(color: Colors.white)),
              ),
              PopupMenuItem(
                value: 'all',
                child: Text('Show All Notes',
                    style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: GestureDetector(
        onTap: () => _openFullScreenNote(),
        onLongPress: _showTemplateChooserAndOpen,
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: const Color(0xFF27272A),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF3F3F46), width: 1),
          ),
          child: const Icon(
            Icons.edit_square,
            color: Colors.white,
            size: 24,
          ),
        ),
      ),
      body: filtered.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.note_alt_outlined,
                        size: 48, color: Color(0xFF52525B)),
                    SizedBox(height: 12),
                    Text(
                      'No notes yet',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFD4D4D8),
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Tap the compose button below to start a blank note, or tap PDF+ above for Slides & Sheets.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF71717A),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 96),
              children: grouped.entries.expand((entry) {
                return [
                  Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 12),
                    child: Text(
                      entry.key,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFE4E4E7),
                      ),
                    ),
                  ),
                  ...entry.value.map((note) {
                    return _SamsungNoteRowItem(
                      note: note,
                      subtitleDate: _itemSubtitleDate(note.updatedAt),
                      onTap: () => _openFullScreenNote(existing: note),
                      onHoldTrigger: () => _showProjectLongPressMenu(note),
                    );
                  }),
                ];
              }).toList(),
            ),
    );
  }
}

class _SamsungNoteRowItem extends StatefulWidget {
  final AirLinkNote note;
  final String subtitleDate;
  final VoidCallback onTap;
  final VoidCallback onHoldTrigger;

  const _SamsungNoteRowItem({
    required this.note,
    required this.subtitleDate,
    required this.onTap,
    required this.onHoldTrigger,
  });

  @override
  State<_SamsungNoteRowItem> createState() => _SamsungNoteRowItemState();
}

class _SamsungNoteRowItemState extends State<_SamsungNoteRowItem> {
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
    final preview = widget.note.thumbnailPreviewText().trim();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _startHold(),
      onTapUp: (_) {
        _cancelHold();
        if (!_triggered) widget.onTap();
      },
      onTapCancel: _cancelHold,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Samsung Notes Mini Document Thumbnail Preview Card
            Container(
              width: 56,
              height: 64,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF18181B),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF27272A),
                  width: 1,
                ),
              ),
              child: widget.note.isLocked
                  ? const Center(
                      child: Icon(Icons.lock_rounded,
                          size: 18, color: Color(0xFFA1A1AA)),
                    )
                  : (preview.isEmpty
                      ? const SizedBox.shrink()
                      : Text(
                          preview,
                          maxLines: 7,
                          overflow: TextOverflow.clip,
                          style: const TextStyle(
                            fontSize: 5.5,
                            height: 1.25,
                            color: Color(0xFFA1A1AA),
                          ),
                        )),
            ),
            const SizedBox(width: 16),
            // Right Side Bold White Title + Subtle Date/Time
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (widget.note.isPinned)
                        const Padding(
                          padding: EdgeInsets.only(right: 5),
                          child: Icon(Icons.push_pin_rounded,
                              size: 13, color: Color(0xFF38BDF8)),
                        ),
                      if (widget.note.isFavorite)
                        const Padding(
                          padding: EdgeInsets.only(right: 5),
                          child: Icon(Icons.star_rounded,
                              size: 14, color: Color(0xFFFBBF24)),
                        ),
                      Expanded(
                        child: Text(
                          widget.note.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        widget.subtitleDate,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF8E8E93),
                        ),
                      ),
                      if (widget.note.docType != 'Note') ...[
                        const SizedBox(width: 8),
                        Text(
                          '• ${widget.note.docType}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF71717A),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateChoice {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final AirLinkNote? Function() builder;

  _TemplateChoice({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.builder,
  });
}

class _SketchStroke {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;

  _SketchStroke({
    required this.points,
    required this.color,
    required this.strokeWidth,
  });

  Map<String, dynamic> toJson() => {
        'color': color.toARGB32(),
        'width': strokeWidth,
        'pts': points.map((p) => [p.dx, p.dy]).toList(),
      };

  factory _SketchStroke.fromJson(Map<String, dynamic> json) {
    final rawPts = json['pts'] as List<dynamic>? ?? const [];
    return _SketchStroke(
      color: Color((json['color'] as num? ?? 0xFFF8FAFC).toInt()),
      strokeWidth: (json['width'] as num? ?? 3.0).toDouble(),
      points: rawPts
          .map((e) => Offset(
                ((e as List<dynamic>)[0] as num).toDouble(),
                (e[1] as num).toDouble(),
              ))
          .toList(),
    );
  }
}

class _SketchPainter extends CustomPainter {
  final List<_SketchStroke> strokes;

  _SketchPainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      if (stroke.points.length < 2) continue;
      final paint = Paint()
        ..color = stroke.color
        ..strokeWidth = stroke.strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      final path = Path()
        ..moveTo(stroke.points.first.dx, stroke.points.first.dy);
      for (int i = 1; i < stroke.points.length; i++) {
        path.lineTo(stroke.points[i].dx, stroke.points[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SketchPainter oldDelegate) => true;
}

class _SamsungStyleNoteEditorPage extends StatefulWidget {
  final AirLinkNote? existingNote;
  final int nextAutoNumber;
  final Future<void> Function(AirLinkNote note) onAutoSave;
  final Future<void> Function(String id) onDelete;
  final Future<void> Function(AirLinkNote note) onSendToPeer;
  final Future<void> Function(AirLinkNote note) onPreviewNote;
  final Future<void> Function(AirLinkNote note) onExportPdf;

  const _SamsungStyleNoteEditorPage({
    this.existingNote,
    required this.nextAutoNumber,
    required this.onAutoSave,
    required this.onDelete,
    required this.onSendToPeer,
    required this.onPreviewNote,
    required this.onExportPdf,
  });

  @override
  State<_SamsungStyleNoteEditorPage> createState() =>
      _SamsungStyleNoteEditorPageState();
}

class _SamsungStyleNoteEditorPageState
    extends State<_SamsungStyleNoteEditorPage> {
  late final String _noteId;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;
  late final TextEditingController _slideTitleCtrl;
  late final TextEditingController _slideBodyCtrl;
  final FocusNode _editorFocus = FocusNode();

  late String _docType;
  late String _tag;
  late String _fontFamily;
  late int _textColorValue;
  late int _bgColorValue;
  late double _lineSpacing;
  late String _textAlign;
  late bool _isPinned;
  late bool _isFavorite;
  late String _lockPin;

  late List<dynamic> _sheetRows;
  late List<dynamic> _slides;
  int _activeSlideIndex = 0;

  // Samsung Notes Tool Mode: 'keyboard', 'pen', 'highlighter', 'eraser'
  String _activeTool = 'keyboard';
  final List<_SketchStroke> _strokes = [];
  _SketchStroke? _currentStroke;

  final List<String> _undoStack = [];
  final List<String> _redoStack = [];
  bool _isApplyingUndoRedo = false;

  Timer? _debounce;

  static const List<int> _paletteColors = [
    0xFFF8FAFC,
    0xFF38BDF8,
    0xFFFBBF24,
    0xFF4ADE80,
    0xFFF87171,
    0xFFC084FC,
  ];

  @override
  void initState() {
    super.initState();
    final savedDrawing = widget.existingNote?.drawingJson ?? '';
    if (savedDrawing.isNotEmpty) {
      try {
        final decoded = jsonDecode(savedDrawing) as List<dynamic>;
        _strokes.addAll(
          decoded.map((e) => _SketchStroke.fromJson(e as Map<String, dynamic>)),
        );
      } catch (_) {}
    }
    _noteId = widget.existingNote?.id ??
        DateTime.now().millisecondsSinceEpoch.toString();
    _titleCtrl =
        TextEditingController(text: widget.existingNote?.title ?? '');
    _contentCtrl =
        TextEditingController(text: widget.existingNote?.content ?? '');
    _docType = widget.existingNote?.docType ?? 'Note';
    _tag = widget.existingNote?.tag ?? 'General';
    _fontFamily = widget.existingNote?.fontFamily ?? 'sans';
    _textColorValue = widget.existingNote?.textColorValue ?? 0xFFF8FAFC;
    _bgColorValue = widget.existingNote?.bgColorValue ?? 0xFF000000;
    _lineSpacing = widget.existingNote?.lineSpacing ?? 1.5;
    _textAlign = widget.existingNote?.textAlign ?? 'left';
    _isPinned = widget.existingNote?.isPinned ?? false;
    _isFavorite = widget.existingNote?.isFavorite ?? false;
    _lockPin = widget.existingNote?.lockPin ?? '';

    _sheetRows = (widget.existingNote?.sheetRows ??
            [
              ['Item', 'Qty / Date', 'Amount'],
              ['Item 1', '1', '0'],
              ['Item 2', '1', '0'],
            ])
        .map((r) => List<String>.from(r as List<dynamic>))
        .toList();

    _slides = (widget.existingNote?.slides ??
            [
              {'title': 'Slide 1 Title', 'body': '• Key point 1\n• Key point 2'},
            ])
        .map((s) => Map<String, String>.from(s as Map))
        .toList();

    final firstSlide = _slides.first as Map<String, String>;
    _slideTitleCtrl = TextEditingController(text: firstSlide['title'] ?? '');
    _slideBodyCtrl = TextEditingController(text: firstSlide['body'] ?? '');
    _undoStack.add(_contentCtrl.text);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _slideTitleCtrl.dispose();
    _slideBodyCtrl.dispose();
    _editorFocus.dispose();
    super.dispose();
  }

  void _syncActiveSlideFromControllers() {
    if (_activeSlideIndex >= 0 && _activeSlideIndex < _slides.length) {
      _slides[_activeSlideIndex] = {
        'title': _slideTitleCtrl.text,
        'body': _slideBodyCtrl.text,
      };
    }
  }

  void _switchToSlide(int index) {
    _syncActiveSlideFromControllers();
    setState(() {
      _activeSlideIndex = index.clamp(0, _slides.length - 1);
      final slide = _slides[_activeSlideIndex] as Map<String, String>;
      _slideTitleCtrl.text = slide['title'] ?? '';
      _slideBodyCtrl.text = slide['body'] ?? '';
    });
  }

  void _addNewSlide() {
    _syncActiveSlideFromControllers();
    setState(() {
      _slides.add({
        'title': 'Slide ${_slides.length + 1}',
        'body': '• Add your points here',
      });
      _activeSlideIndex = _slides.length - 1;
      final slide = _slides[_activeSlideIndex] as Map<String, String>;
      _slideTitleCtrl.text = slide['title'] ?? '';
      _slideBodyCtrl.text = slide['body'] ?? '';
    });
    _scheduleAutoSave();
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

    if (_docType == 'Presentation' && _slides.isNotEmpty) {
      final st = ((_slides.first as Map)['title'] ?? '').toString().trim();
      if (st.isNotEmpty && st != 'Slide 1 Title') return st;
    }

    if (_docType == 'Sheet' && _sheetRows.length > 1) {
      final firstCell = (_sheetRows[1] as List<dynamic>).first.toString().trim();
      if (firstCell.isNotEmpty && firstCell != 'Item 1') {
        return '$firstCell Sheet';
      }
    }

    final firstNonEmptyLine = _contentCtrl.text
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'^[#\-\*\[\]\sxX\|]+'), '').trim())
        .firstWhere((l) => l.isNotEmpty, orElse: () => '');

    if (firstNonEmptyLine.isNotEmpty) {
      return firstNonEmptyLine.length <= 36
          ? firstNonEmptyLine
          : '${firstNonEmptyLine.substring(0, 36)}...';
    }
    return 'Note #${widget.nextAutoNumber}';
  }

  AirLinkNote _buildCurrentNote() {
    _syncActiveSlideFromControllers();
    final body = _contentCtrl.text;
    return AirLinkNote(
      id: _noteId,
      title: _autoGenerateTitle(),
      content: body,
      docType: _docType,
      tag: _tag,
      fontFamily: _fontFamily,
      textColorValue: _textColorValue,
      bgColorValue: _bgColorValue,
      lineSpacing: _lineSpacing,
      textAlign: _textAlign,
      sheetRows: _sheetRows
          .map((r) => List<String>.from(r as List<dynamic>))
          .toList(),
      slides:
          _slides.map((s) => Map<String, String>.from(s as Map)).toList(),
      isPinned: _isPinned,
      isFavorite: _isFavorite,
      lockPin: _lockPin,
      isHtmlCode: _looksLikeHtml(body),
      updatedAt: DateTime.now(),
    );
  }

  void _scheduleAutoSave() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      await _commitSaveNow();
    });
  }

  Future<void> _commitSaveNow() async {
    final hasAnyContent = _titleCtrl.text.trim().isNotEmpty ||
        _contentCtrl.text.trim().isNotEmpty ||
        _docType != 'Note';
    if (!hasAnyContent && widget.existingNote == null) return;
    final note = _buildCurrentNote();
    await widget.onAutoSave(note);
  }

  void _insertSnippet(String snippet) {
    final ctrl = _docType == 'Presentation' ? _slideBodyCtrl : _contentCtrl;
    final text = ctrl.text;
    final sel = ctrl.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final updated = text.replaceRange(start, end, snippet);
    ctrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + snippet.length),
    );
    if (_docType == 'Note') _recordUndo(updated);
    _scheduleAutoSave();
  }

  void _recordUndo(String text) {
    if (_isApplyingUndoRedo) return;
    if (_undoStack.isEmpty || _undoStack.last != text) {
      _undoStack.add(text);
      if (_undoStack.length > 40) _undoStack.removeAt(0);
      _redoStack.clear();
    }
  }

  void _undo() {
    if (_strokes.isNotEmpty && _activeTool != 'keyboard') {
      setState(() => _strokes.removeLast());
      return;
    }
    if (_undoStack.length <= 1) return;
    _isApplyingUndoRedo = true;
    final current = _undoStack.removeLast();
    _redoStack.add(current);
    final prev = _undoStack.last;
    _contentCtrl.value = TextEditingValue(
      text: prev,
      selection: TextSelection.collapsed(offset: prev.length),
    );
    _isApplyingUndoRedo = false;
    _scheduleAutoSave();
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    _isApplyingUndoRedo = true;
    final next = _redoStack.removeLast();
    _undoStack.add(next);
    _contentCtrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _isApplyingUndoRedo = false;
    _scheduleAutoSave();
  }

  double _computeNumericTotalForLastColumn() {
    if (_sheetRows.length <= 1) return 0.0;
    double sum = 0.0;
    for (int r = 1; r < _sheetRows.length; r++) {
      final row = _sheetRows[r] as List<dynamic>;
      if (row.isEmpty) continue;
      final raw = row.last.toString().replaceAll(RegExp(r'[^0-9.\-]'), '');
      final val = double.tryParse(raw);
      if (val != null) sum += val;
    }
    return sum;
  }

  Future<void> _editSheetCell(int r, int c) async {
    final row = _sheetRows[r] as List<String>;
    final cellCtrl = TextEditingController(text: row[c]);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161618),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          r == 0 ? 'Edit Column Header' : 'Edit Cell (Row $r, Col ${c + 1})',
          style: const TextStyle(
              fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        content: TextField(
          controller: cellCtrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFF222226),
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel',
                style: TextStyle(color: Color(0xFF9CA3AF))),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                row[c] = cellCtrl.text;
              });
              Navigator.pop(ctx);
              _scheduleAutoSave();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.brandBlue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  Future<void> _showInsertAndModeSheet() async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161618),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFF3F3F46),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.description_outlined,
                      color: Colors.white),
                  title: const Text('Switch to Standard Note Mode',
                      style: TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _docType = 'Note');
                    _scheduleAutoSave();
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.slideshow_rounded,
                      color: Color(0xFFF59E0B)),
                  title: const Text('Switch to PowerPoint Slide Deck',
                      style: TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _docType = 'Presentation');
                    _scheduleAutoSave();
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.table_chart_rounded,
                      color: AppTheme.statusGreen),
                  title: const Text('Switch to Excel Spreadsheet Grid',
                      style: TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _docType = 'Sheet');
                    _scheduleAutoSave();
                  },
                ),
                const Divider(color: Color(0xFF27272A)),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.check_box_outlined,
                      color: Color(0xFF38BDF8)),
                  title: const Text('Insert To-Do Checkbox ([ ])',
                      style: TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _insertSnippet('\n[ ] ');
                  },
                ),
                ListTile(
                  dense: true,
                  leading:
                      const Icon(Icons.title_rounded, color: Colors.white70),
                  title: const Text('Insert Heading (#)',
                      style: TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _insertSnippet('\n# ');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _pageCounterBadge() {
    if (_docType == 'Presentation') {
      return '${_activeSlideIndex + 1}/${_slides.length}';
    }
    if (_docType == 'Sheet') {
      final total = _computeNumericTotalForLastColumn();
      return 'Σ ${total.toStringAsFixed(total % 1 == 0 ? 0 : 2)} • ${_sheetRows.length}R';
    }
    return '1/1';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        _debounce?.cancel();
        unawaited(_commitSaveNow());
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white, size: 20),
            onPressed: () async {
              _debounce?.cancel();
              await _commitSaveNow();
              if (context.mounted) Navigator.pop(context);
            },
          ),
          titleSpacing: 0,
          title: TextField(
            controller: _titleCtrl,
            onChanged: (_) => _scheduleAutoSave(),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
            decoration: const InputDecoration(
              hintText: 'Title',
              hintStyle: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: Color(0xFF71717A),
              ),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
          actions: [
            // Reading / Slideshow Present Icon (Samsung Notes Book Icon)
            IconButton(
              tooltip: 'Reading / Slideshow Mode',
              onPressed: () async {
                await _commitSaveNow();
                await widget.onPreviewNote(_buildCurrentNote());
              },
              icon: const Icon(Icons.menu_book_outlined,
                  color: Colors.white, size: 22),
            ),
            // + Insert / Switch Mode (Slides, Sheet, Checkbox)
            IconButton(
              tooltip: 'Insert / Switch Mode',
              onPressed: _showInsertAndModeSheet,
              icon: const Icon(Icons.add_rounded,
                  color: Colors.white, size: 26),
            ),
            // 3-Dots More Menu (PDF Export, Offline Send, Tags, Font)
            PopupMenuButton<String>(
              color: const Color(0xFF1C1C1F),
              icon: const Icon(Icons.more_vert_rounded,
                  color: Colors.white, size: 23),
              onSelected: (val) async {
                if (val == 'pdf') {
                  await _commitSaveNow();
                  await widget.onExportPdf(_buildCurrentNote());
                } else if (val == 'send') {
                  await _commitSaveNow();
                  await widget.onSendToPeer(_buildCurrentNote());
                } else if (val == 'font') {
                  setState(() {
                    _fontFamily = _fontFamily == 'sans'
                        ? 'serif'
                        : (_fontFamily == 'serif' ? 'mono' : 'sans');
                  });
                  _scheduleAutoSave();
                } else if (val == 'tag') {
                  const tags = ['General', 'Study', 'Work', 'Personal', 'Code'];
                  setState(() {
                    _tag = tags[(tags.indexOf(_tag) + 1) % tags.length];
                  });
                  _scheduleAutoSave();
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'pdf',
                  child: Text('Save as PDF',
                      style: TextStyle(color: Colors.white)),
                ),
                const PopupMenuItem(
                  value: 'send',
                  child: Text('Send Offline to Peer',
                      style: TextStyle(color: Colors.white)),
                ),
                PopupMenuItem(
                  value: 'tag',
                  child: Text('Folder Tag: #$_tag',
                      style: const TextStyle(color: Colors.white)),
                ),
                PopupMenuItem(
                  value: 'font',
                  child: Text('Font: ${_fontFamily.toUpperCase()}',
                      style: const TextStyle(color: Colors.white)),
                ),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            // Samsung Notes Signature Dark Icon Toolbar
            Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: const BoxDecoration(
                color: Color(0xFF222225),
                border: Border(
                  top: BorderSide(color: Color(0xFF2E2E32), width: 0.6),
                  bottom: BorderSide(color: Color(0xFF2E2E32), width: 0.6),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _SamsungToolIcon(
                    icon: Icons.keyboard_alt_outlined,
                    selected: _activeTool == 'keyboard',
                    onTap: () {
                      setState(() => _activeTool = 'keyboard');
                      _editorFocus.requestFocus();
                    },
                  ),
                  _SamsungToolIcon(
                    icon: Icons.edit_outlined,
                    selected: _activeTool == 'pen',
                    accent: const Color(0xFF60A5FA),
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      setState(() => _activeTool = 'pen');
                    },
                  ),
                  _SamsungToolIcon(
                    icon: Icons.border_color_outlined,
                    selected: _activeTool == 'highlighter',
                    accent: const Color(0xFFFBBF24),
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      setState(() => _activeTool = 'highlighter');
                    },
                  ),
                  _SamsungToolIcon(
                    icon: Icons.auto_fix_normal_outlined,
                    selected: _activeTool == 'eraser',
                    onTap: () {
                      setState(() {
                        if (_strokes.isNotEmpty) _strokes.removeLast();
                      });
                    },
                  ),
                  _SamsungToolIcon(
                    icon: Icons.crop_free_rounded,
                    selected: false,
                    onTap: () {
                      setState(() => _strokes.clear());
                    },
                  ),
                  _SamsungToolIcon(
                    icon: Icons.undo_rounded,
                    selected: false,
                    onTap: _undo,
                  ),
                  _SamsungToolIcon(
                    icon: Icons.redo_rounded,
                    selected: false,
                    onTap: _redo,
                  ),
                  _SamsungToolIcon(
                    icon: Icons.format_color_text_rounded,
                    selected: false,
                    accent: Color(_textColorValue),
                    onTap: () {
                      final idx = _paletteColors.indexOf(_textColorValue);
                      setState(() {
                        _textColorValue =
                            _paletteColors[(idx + 1) % _paletteColors.length];
                      });
                      _scheduleAutoSave();
                    },
                  ),
                ],
              ),
            ),

            // Optional Contextual Sub-Bar when in Sheet or Presentation Mode
            if (_docType == 'Sheet')
              Container(
                height: 40,
                color: const Color(0xFF141416),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          final cols = (_sheetRows.first as List).length;
                          _sheetRows.add(List<String>.filled(cols, ''));
                        });
                        _scheduleAutoSave();
                      },
                      icon: const Icon(Icons.add_rounded,
                          size: 16, color: Color(0xFF38BDF8)),
                      label: const Text('+ Row',
                          style: TextStyle(
                              color: Color(0xFF38BDF8), fontSize: 12)),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          for (int r = 0; r < _sheetRows.length; r++) {
                            (_sheetRows[r] as List<String>).add(r == 0
                                ? 'Col ${(_sheetRows[0] as List).length + 1}'
                                : '');
                          }
                        });
                        _scheduleAutoSave();
                      },
                      icon: const Icon(Icons.add_rounded,
                          size: 16, color: Color(0xFF38BDF8)),
                      label: const Text('+ Col',
                          style: TextStyle(
                              color: Color(0xFF38BDF8), fontSize: 12)),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        final total = _computeNumericTotalForLastColumn();
                        setState(() {
                          final cols = (_sheetRows.first as List).length;
                          final row = List<String>.filled(cols, '');
                          row[0] = 'TOTAL';
                          row[cols - 1] = total
                              .toStringAsFixed(total % 1 == 0 ? 0 : 2);
                          _sheetRows.add(row);
                        });
                        _scheduleAutoSave();
                      },
                      child: const Text('Σ Auto-Sum',
                          style: TextStyle(
                              color: AppTheme.statusGreen,
                              fontWeight: FontWeight.w700,
                              fontSize: 12)),
                    ),
                  ],
                ),
              )
            else if (_docType == 'Presentation')
              Container(
                height: 44,
                color: const Color(0xFF141416),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _slides.length + 1,
                  itemBuilder: (ctx, idx) {
                    if (idx == _slides.length) {
                      return GestureDetector(
                        onTap: _addNewSlide,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF27272A),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Center(
                            child: Text('+ Slide',
                                style: TextStyle(
                                    color: Color(0xFF38BDF8),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ),
                      );
                    }
                    final active = idx == _activeSlideIndex;
                    return GestureDetector(
                      onTap: () => _switchToSlide(idx),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: active
                              ? AppTheme.brandBlue
                              : const Color(0xFF222225),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Text(
                            'Slide ${idx + 1}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: active
                                  ? Colors.white
                                  : const Color(0xFF9CA3AF),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

            // Pitch-Black Full-Screen Writing / Drawing / Sheet / Slide Canvas
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
                      child: _docType == 'Sheet'
                          ? SingleChildScrollView(
                              scrollDirection: Axis.vertical,
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Table(
                                  defaultColumnWidth:
                                      const FixedColumnWidth(118),
                                  border: TableBorder.all(
                                    color: const Color(0xFF27272A),
                                    width: 1,
                                  ),
                                  children: List.generate(_sheetRows.length,
                                      (rIdx) {
                                    final row =
                                        _sheetRows[rIdx] as List<String>;
                                    final isHeader = rIdx == 0;
                                    return TableRow(
                                      decoration: BoxDecoration(
                                        color: isHeader
                                            ? const Color(0xFF18181B)
                                            : Colors.black,
                                      ),
                                      children:
                                          List.generate(row.length, (cIdx) {
                                        return InkWell(
                                          onTap: () =>
                                              _editSheetCell(rIdx, cIdx),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 11),
                                            child: Text(
                                              row[cIdx].isEmpty
                                                  ? (isHeader
                                                      ? 'Header'
                                                      : '—')
                                                  : row[cIdx],
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: isHeader
                                                    ? FontWeight.w700
                                                    : FontWeight.w400,
                                                color: isHeader
                                                    ? const Color(0xFF38BDF8)
                                                    : Color(_textColorValue),
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                    );
                                  }),
                                ),
                              ),
                            )
                          : (_docType == 'Presentation'
                              ? Column(
                                  children: [
                                    TextField(
                                      controller: _slideTitleCtrl,
                                      onChanged: (_) => _scheduleAutoSave(),
                                      style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFFBBF24),
                                      ),
                                      decoration: InputDecoration(
                                        hintText:
                                            'Slide ${_activeSlideIndex + 1} Heading...',
                                        hintStyle: const TextStyle(
                                            color: Color(0xFF52525B)),
                                        border: InputBorder.none,
                                      ),
                                    ),
                                    Expanded(
                                      child: TextField(
                                        controller: _slideBodyCtrl,
                                        onChanged: (_) => _scheduleAutoSave(),
                                        maxLines: null,
                                        expands: true,
                                        textAlignVertical:
                                            TextAlignVertical.top,
                                        style: TextStyle(
                                          fontSize: 16,
                                          height: _lineSpacing,
                                          color: Color(_textColorValue),
                                        ),
                                        decoration: const InputDecoration(
                                          hintText:
                                              'Write slide points here...',
                                          hintStyle: TextStyle(
                                              color: Color(0xFF52525B)),
                                          border: InputBorder.none,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : TextField(
                                  controller: _contentCtrl,
                                  focusNode: _editorFocus,
                                  autofocus: widget.existingNote == null,
                                  onChanged: (val) {
                                    _recordUndo(val);
                                    _scheduleAutoSave();
                                  },
                                  maxLines: null,
                                  expands: true,
                                  cursorColor: const Color(0xFF3B82F6),
                                  cursorWidth: 2,
                                  textAlignVertical: TextAlignVertical.top,
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    height: _lineSpacing,
                                    color: Color(_textColorValue),
                                    fontFamily: _fontFamily == 'mono'
                                        ? 'monospace'
                                        : (_fontFamily == 'serif'
                                            ? 'serif'
                                            : null),
                                  ),
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                  ),
                                )),
                    ),
                  ),

                  // Freehand Pen / Highlighter Sketch Overlay (active when Pen/Highlighter selected)
                  Positioned.fill(
                    child: IgnorePointer(
                      ignoring: _activeTool == 'keyboard',
                      child: GestureDetector(
                        onPanStart: (details) {
                          setState(() {
                            _currentStroke = _SketchStroke(
                              points: [details.localPosition],
                              color: _activeTool == 'highlighter'
                                  ? const Color(0x66FBBF24)
                                  : Color(_textColorValue),
                              strokeWidth:
                                  _activeTool == 'highlighter' ? 14.0 : 2.8,
                            );
                            _strokes.add(_currentStroke!);
                          });
                        },
                        onPanUpdate: (details) {
                          setState(() {
                            _currentStroke?.points.add(details.localPosition);
                          });
                        },
                        onPanEnd: (_) => _currentStroke = null,
                        child: CustomPaint(
                          painter: _SketchPainter(_strokes),
                        ),
                      ),
                    ),
                  ),

                  // Samsung Notes Bottom-Right Subtle Page/Slide Indicator ("1/1")
                  Positioned(
                    right: 16,
                    bottom: 10,
                    child: Text(
                      _pageCounterBadge(),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF71717A),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SamsungToolIcon extends StatelessWidget {
  final IconData icon;
  final bool selected;
  final Color? accent;
  final VoidCallback onTap;

  const _SamsungToolIcon({
    required this.icon,
    required this.selected,
    this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? const Color(0xFF3F3F46) : Colors.transparent,
        ),
        child: Icon(
          icon,
          size: 20,
          color: accent ?? (selected ? Colors.white : const Color(0xFFA1A1AA)),
        ),
      ),
    );
  }
}