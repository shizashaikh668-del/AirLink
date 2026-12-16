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
  final String docType;
  final String tag;
  final String fontFamily;
  final int textColorValue;
  final int bgColorValue;
  final double lineSpacing;
  final String textAlign;
  final List<dynamic> sheetRows;
  final List<dynamic> slides;
  final bool isPinned;
  final bool isFavorite;
  final String lockPin;
  final bool isHtmlCode;
  final DateTime updatedAt;

  AirLinkNote({
    required this.id,
    required this.title,
    required this.content,
    this.docType = 'Note',
    this.tag = 'General',
    this.fontFamily = 'sans',
    this.textColorValue = 0xFFF8FAFC,
    this.bgColorValue = 0xFF0F172A,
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
        ? rawSlides.map((s) => Map<String, String>.from(s as Map)).toList()
        : [
            {
              'title': json['title'] as String? ?? 'Slide 1',
              'body': json['content'] as String? ?? '',
            }
          ];

    return AirLinkNote(
      id: json['id'] as String? ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? 'Untitled File',
      content: json['content'] as String? ?? '',
      docType: json['docType'] as String? ?? 'Note',
      tag: json['tag'] as String? ?? 'General',
      fontFamily: json['fontFamily'] as String? ?? 'sans',
      textColorValue: json['textColorValue'] as int? ?? 0xFFF8FAFC,
      bgColorValue: json['bgColorValue'] as int? ?? 0xFF0F172A,
      lineSpacing: (json['lineSpacing'] as num?)?.toDouble() ?? 1.5,
      textAlign: json['textAlign'] as String? ?? 'left',
      sheetRows: parsedRows,
      slides: parsedSlides,
      isPinned: json['isPinned'] as bool? ?? false,
      isFavorite: json['isFavorite'] as bool? ?? false,
      lockPin: json['lockPin'] as String? ?? '',
      isHtmlCode: json['isHtmlCode'] as bool? ?? false,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  String summarySnippet() {
    if (docType == 'Sheet') {
      final rowsCount = sheetRows.length;
      final colsCount = sheetRows.isNotEmpty ? sheetRows.first.length : 0;
      final header = sheetRows.isNotEmpty ? sheetRows.first.join(' • ') : '';
      return '$rowsCount rows × $colsCount cols${header.isNotEmpty ? ' ($header)' : ''}';
    }
    if (docType == 'Presentation') {
      final firstSlide = slides.isNotEmpty ? (slides.first['title'] ?? '') : '';
      return '${slides.length} Slide${slides.length == 1 ? '' : 's'}${firstSlide.isNotEmpty ? ' • $firstSlide' : ''}';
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
          backgroundColor: Color(0xFF1E293B),
        ),
      );
    }
  }

  Future<void> _shareToExternalApps(AirLinkNote note) async {
    final exported = await _writeNoteToExportFile(note);
    final plainSummary = note.docType == 'Sheet'
        ? note.sheetRows.map((r) => r.join(' | ')).join('\n')
        : (note.docType == 'Presentation'
            ? note.slides
                .map((s) => '${s['title']}\n${s['body']}')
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
                            '${note.docType} • ${note.tag} • Choose an action',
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
                const Divider(color: AppTheme.cardBorder, height: 20),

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
                    note.isPinned ? 'Unpin Project' : 'Pin Project to Top',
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

                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.picture_as_pdf_rounded,
                    color: Color(0xFFFB7185),
                  ),
                  title: const Text(
                    'Save / Export as PDF',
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
    final bgHex = forPrintPdf
        ? '#FFFFFF'
        : '#${(note.bgColorValue & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final pageBg = forPrintPdf ? '#FFFFFF' : '#060B19';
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
          '.card{background:$bgHex;border:1px solid rgba(56,189,248,0.35);border-radius:16px;padding:22px;margin-bottom:18px;}')
      ..writeln(
          '.badge{display:inline-block;font-size:11px;font-weight:700;color:#0284C7;background:rgba(56,189,248,0.16);padding:3px 10px;border-radius:10px;margin-bottom:10px;}')
      ..writeln('h1{margin:0 0 12px 0;font-size:23px;}')
      ..writeln('h2{margin:12px 0 8px 0;font-size:18px;color:#0284C7;}')
      ..writeln(
          'table{width:100%;border-collapse:collapse;margin:12px 0;font-size:13px;}')
      ..writeln(
          'th,td{border:1px solid rgba(148,163,184,0.45);padding:9px 10px;text-align:left;}')
      ..writeln('th{background:rgba(13,110,253,0.18);font-weight:700;}')
      ..writeln('</style></head><body>');

    if (note.docType == 'Sheet') {
      buffer.writeln('<div class="card">');
      buffer.writeln('<div class="badge">AirLink Sheet • ${note.tag}</div>');
      buffer.writeln('<h1>${_escapeHtml(note.title)}</h1>');
      buffer.writeln('<table>');
      for (int r = 0; r <note.sheetRows.length; r++) {
        final row = note.sheetRows[r];
        final tag = r == 0 ? 'th' : 'td';
        buffer.writeln(
            '<tr>${row.map((c) => '<$tag>${_escapeHtml(c)}</$tag>').join()}</tr>');
      }
      buffer.writeln('</table></div>');
    } else if (note.docType == 'Presentation') {
      for (int i = 0; i <note.slides.length; i++) {
        final s = note.slides[i];
        buffer.writeln('<div class="card">');
        buffer.writeln(
            '<div class="badge">Slide ${i + 1} of ${note.slides.length}</div>');
        buffer.writeln(
            '<h1>${_escapeHtml(s['title'] ?? 'Slide ${i + 1}')}</h1>');
        buffer.writeln(_markdownLikeToHtml(s['body'] ?? ''));
        buffer.writeln('</div>');
      }
    } else {
      buffer.writeln('<div class="card">');
      buffer.writeln('<div class="badge">${note.tag}</div>');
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
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final templates = [
          _TemplateChoice(
            title: 'Blank Note',
            subtitle: 'Free-form rich writing, checklists & formatting',
            icon: Icons.description_rounded,
            color: const Color(0xFF38BDF8),
            builder: () => null,
          ),
          _TemplateChoice(
            title: 'PowerPoint Slide Deck',
            subtitle:
                'Multi-slide presentation with visual slide deck & slideshow',
            icon: Icons.slideshow_rounded,
            color: const Color(0xFFF59E0B),
            builder: () => AirLinkNote(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              title: 'Presentation #${_notes.length + 1}',
              content: '',
              docType: 'Presentation',
              tag: 'Work',
              bgColorValue: 0xFF172554,
              slides: const [
                {
                  'title': 'Project Overview',
                  'body':
                      '• Objective & Vision\n• Key Milestones\n• Target Outcome',
                },
                {
                  'title': 'Action Plan & Summary',
                  'body':
                      '• Phase 1: Setup & Research\n• Phase 2: Execution & Review',
                },
              ],
              updatedAt: DateTime.now(),
            ),
          ),
          _TemplateChoice(
            title: 'Excel Hisab / Expense Sheet',
            subtitle:
                'Interactive spreadsheet grid with +Row, +Col & Auto-Sum',
            icon: Icons.table_chart_rounded,
            color: AppTheme.statusGreen,
            builder: () => AirLinkNote(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              title: 'Expense Sheet #${_notes.length + 1}',
              content: '',
              docType: 'Sheet',
              tag: 'Personal',
              sheetRows: const [
                ['Item / Description', 'Date', 'Amount'],
                ['Books & Notes', 'Today', '450'],
                ['Travel / Metro', 'Today', '120'],
                ['Snacks & Tea', 'Today', '80'],
              ],
              updatedAt: DateTime.now(),
            ),
          ),
          _TemplateChoice(
            title: 'College / Exam Study Notes',
            subtitle:
                'Structured study template with key definitions & checklist',
            icon: Icons.school_rounded,
            color: const Color(0xFFC084FC),
            builder: () => AirLinkNote(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              title: 'Study Notes #${_notes.length + 1}',
              docType: 'Note',
              tag: 'Study',
              content:
                  '# Chapter / Topic Name\n\n## Key Definitions\n• Definition 1:\n• Definition 2:\n\n## Exam Revision Checklist\n[ ] Read full chapter summary\n[ ] Practice previous year questions\n[ ] Revise formulas & diagrams',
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
                  'Create New Studio File',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Start from a blank canvas or pick a ready-made template',
                  style:
                      TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 12),
                ...templates.map((t) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: AppTheme.cardDecoration(radius: 14),
                    child: ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: t.color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(t.icon, color: t.color, size: 22),
                      ),
                      title: Text(
                        t.title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      subtitle: Text(
                        t.subtitle,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios_rounded,
                          size: 14, color: AppTheme.textMuted),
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
        builder: (_) => _FullScreenStudioEditorPage(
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
            n.tag.toLowerCase().contains(q) ||
            n.summarySnippet().toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AirLinkTopBar(
        title: 'AirLink Studio',
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: IconButton(
              tooltip: 'New Note / Presentation / Sheet',
              onPressed: _showTemplateChooserAndOpen,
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
        onPressed: _showTemplateChooserAndOpen,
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
                      hintText: 'Search files, tags (Study, Work), slides...',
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
              'Tip: Hold any project for 2 sec to Favourite, Pin, Lock, Save PDF, Share or Delete',
              style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted),
            ),
          ),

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
                    'No Saved Studio Files Yet',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Create Notes, Visual Slide Decks, or Excel Sheets with Auto-Sum, Templates, PDF Export & Auto-Save.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: _showTemplateChooserAndOpen,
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
                                  '${note.docType} • ${note.tag} • ${_formatDate(note.updatedAt)}',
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
                            : (note.summarySnippet().isEmpty
                                ? 'Tap to open & edit file...'
                                : note.summarySnippet()),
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
  final Future<void> Function(AirLinkNote note) onExportPdf;

  const _FullScreenStudioEditorPage({
    this.existingNote,
    required this.nextAutoNumber,
    required this.onAutoSave,
    required this.onDelete,
    required this.onSendToPeer,
    required this.onPreviewNote,
    required this.onExportPdf,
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
  late final TextEditingController _slideTitleCtrl;
  late final TextEditingController _slideBodyCtrl;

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

  final List<String> _undoStack = [];
  final List<String> _redoStack = [];
  bool _isApplyingUndoRedo = false;

  Timer? _debounce;
  String _saveStatus = 'Auto-save active';

  static const List<String> _tags = [
    'General',
    'Study',
    'Work',
    'Personal',
    'Code',
  ];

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
    _tag = widget.existingNote?.tag ?? 'General';
    _fontFamily = widget.existingNote?.fontFamily ?? 'sans';
    _textColorValue = widget.existingNote?.textColorValue ?? 0xFFF8FAFC;
    _bgColorValue = widget.existingNote?.bgColorValue ?? 0xFF0F172A;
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
        .map((r) => List<String>.from(r))
        .toList();

    _slides = (widget.existingNote?.slides ??
            [
              {'title': 'Slide 1 Title', 'body': '• Key point 1\n• Key point 2'},
            ])
        .map((s) => Map<String, String>.from(s))
        .toList();

    _slideTitleCtrl =
        TextEditingController(text: _slides.first['title'] ?? '');
    _slideBodyCtrl = TextEditingController(text: _slides.first['body'] ?? '');
    _undoStack.add(_contentCtrl.text);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _slideTitleCtrl.dispose();
    _slideBodyCtrl.dispose();
    super.dispose();
  }

  void _syncActiveSlideFromControllers() {
    if (_activeSlideIndex>= 0 && _activeSlideIndex <_slides.length) {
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
      _slideTitleCtrl.text = _slides[_activeSlideIndex]['title'] ?? '';
      _slideBodyCtrl.text = _slides[_activeSlideIndex]['body'] ?? '';
    });
  }

  void _addNewSlide() {
    _syncActiveSlideFromControllers();
    setState(() {
      _slides.add({
        'title': 'Slide ${_slides.length + 1}',
        'body': '• Add your bullet points here',
      });
      _activeSlideIndex = _slides.length - 1;
      _slideTitleCtrl.text = _slides[_activeSlideIndex]['title'] ?? '';
      _slideBodyCtrl.text = _slides[_activeSlideIndex]['body'] ?? '';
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
      final st = (_slides.first['title'] ?? '').trim();
      if (st.isNotEmpty && st != 'Slide 1 Title') return st;
    }

    if (_docType == 'Sheet' && _sheetRows.length> 1) {
      final firstCell = _sheetRows[1].first.trim();
      if (firstCell.isNotEmpty && firstCell != 'Item 1') {
        return '$firstCell Sheet';
      }
    }

    final firstNonEmptyLine = _contentCtrl.text
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'^[#\-\*\[\]\sxX\|]+'), '').trim())
        .firstWhere((l) => l.isNotEmpty, orElse: () => '');

    if (firstNonEmptyLine.isNotEmpty) {
      return firstNonEmptyLine.length <= 34
          ? firstNonEmptyLine
          : '${firstNonEmptyLine.substring(0, 34)}...';
    }
    return '$_docType #${widget.nextAutoNumber}';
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
      sheetRows: _sheetRows.map((r) => List<String>.from(r)).toList(),
      slides: _slides.map((s) => Map<String, String>.from(s)).toList(),
      isPinned: _isPinned,
      isFavorite: _isFavorite,
      lockPin: _lockPin,
      isHtmlCode: _looksLikeHtml(body),
      updatedAt: DateTime.now(),
    );
  }

  void _scheduleAutoSave() {
    setState(() => _saveStatus = 'Saving file...');
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      await _commitSaveNow();
    });
  }

  Future<void> _commitSaveNow() async {
    final note = _buildCurrentNote();
    await widget.onAutoSave(note);
    if (mounted) {
      setState(() => _saveStatus = 'Saved as "${note.title}" ✓');
    }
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
    if (_docType == 'Note') {
      _recordUndo(updated);
    }
    _scheduleAutoSave();
  }

  void _recordUndo(String text) {
    if (_isApplyingUndoRedo) return;
    if (_undoStack.isEmpty || _undoStack.last != text) {
      _undoStack.add(text);
      if (_undoStack.length> 40) _undoStack.removeAt(0);
      _redoStack.clear();
    }
  }

  void _undo() {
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

  double _computeNumericTotalForLastColumn() {
    if (_sheetRows.length <= 1) return 0.0;
    double sum = 0.0;
    for (int r = 1; r <_sheetRows.length; r++) {
      final row = _sheetRows[r];
      if (row.isEmpty) continue;
      final raw = row.last.replaceAll(RegExp(r'[^0-9.\-]'), '');
      final val = double.tryParse(raw);
      if (val != null) sum += val;
    }
    return sum;
  }

  Future<void> _editSheetCell(int r, int c) async {
    final cellCtrl = TextEditingController(text: _sheetRows[r][c]);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          r == 0 ? 'Edit Column Header' : 'Edit Cell (Row $r, Col ${c + 1})',
          style: const TextStyle(
              fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white),
        ),
        content: TextField(
          controller: cellCtrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: InputDecoration(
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
              setState(() {
                _sheetRows[r][c] = cellCtrl.text;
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

  String _liveFooterStats() {
    if (_docType == 'Sheet') {
      final total = _computeNumericTotalForLastColumn();
      return '${_sheetRows.length} Rows × ${_sheetRows.first.length} Cols • Last Col Sum: ${total.toStringAsFixed(total % 1 == 0 ? 0 : 2)}';
    }
    if (_docType == 'Presentation') {
      return 'Slide ${_activeSlideIndex + 1} of ${_slides.length} • Tap thumbnails above to switch slides';
    }
    final words = _contentCtrl.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    return 'Words: $words • Chars: ${_contentCtrl.text.length}';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        _debounce?.cancel();
        unawaited(widget.onAutoSave(_buildCurrentNote()));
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
            if (_docType == 'Note') ...[
              IconButton(
                tooltip: 'Undo',
                onPressed: _undoStack.length> 1 ? _undo : null,
                icon: Icon(Icons.undo_rounded,
                    size: 20,
                    color: _undoStack.length> 1
                        ? Colors.white
                        : AppTheme.textMuted),
              ),
              IconButton(
                tooltip: 'Redo',
                onPressed: _redoStack.isNotEmpty ? _redo : null,
                icon: Icon(Icons.redo_rounded,
                    size: 20,
                    color: _redoStack.isNotEmpty
                        ? Colors.white
                        : AppTheme.textMuted),
              ),
            ],
            IconButton(
              tooltip: 'Present / Preview File',
              onPressed: () async {
                await _commitSaveNow();
                await widget.onPreviewNote(_buildCurrentNote());
              },
              icon: const Icon(Icons.play_circle_fill_rounded,
                  color: Color(0xFF38BDF8), size: 23),
            ),
            IconButton(
              tooltip: 'Save as PDF',
              onPressed: () async {
                await _commitSaveNow();
                await widget.onExportPdf(_buildCurrentNote());
              },
              icon: const Icon(Icons.picture_as_pdf_rounded,
                  color: Color(0xFFFB7185), size: 21),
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
          ],
        ),
        body: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: AppTheme.surfaceDark,
              child: Row(
                children: [
                  ...['Note', 'Presentation', 'Sheet'].map((mode) {
                    final active = _docType == mode;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _docType = mode);
                          _scheduleAutoSave();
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
                              color: active
                                  ? Colors.white
                                  : AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () {
                      final idx = _tags.indexOf(_tag);
                      setState(() => _tag = _tags[(idx + 1) % _tags.length]);
                      _scheduleAutoSave();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: const Color(0x1F38BDF8),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color:
                                const Color(0xFF38BDF8).withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        '#$_tag',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF38BDF8),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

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
                  if (_docType == 'Sheet') ...[
                    _ToolChip(
                      label: '+ Row',
                      onTap: () {
                        setState(() {
                          final cols = _sheetRows.first.length;
                          _sheetRows.add(List<String>.filled(cols, ''));
                        });
                        _scheduleAutoSave();
                      },
                    ),
                    _ToolChip(
                      label: '+ Col',
                      onTap: () {
                        setState(() {
                          for (int r = 0; r <_sheetRows.length; r++) {
                            _sheetRows[r].add(r == 0
                                ? 'Col ${_sheetRows[0].length + 1}'
                                : '');
                          }
                        });
                        _scheduleAutoSave();
                      },
                    ),
                    _ToolChip(
                      label: 'Σ Add Total Row',
                      onTap: () {
                        final total = _computeNumericTotalForLastColumn();
                        setState(() {
                          final cols = _sheetRows.first.length;
                          final row = List<String>.filled(cols, '');
                          row[0] = 'TOTAL';
                          row[cols - 1] = total
                              .toStringAsFixed(total % 1 == 0 ? 0 : 2);
                          _sheetRows.add(row);
                        });
                        _scheduleAutoSave();
                      },
                    ),
                  ] else ...[
                    _ToolChip(
                      label: 'H1 Title',
                      onTap: () => _insertSnippet('\n# '),
                    ),
                    _ToolChip(
                      label: 'H2 Sub',
                      onTap: () => _insertSnippet('\n## '),
                    ),
                    _ToolChip(
                      label: '☑ Check',
                      onTap: () => _insertSnippet('\n[ ] '),
                    ),
                    _ToolChip(
                      label: '• Bullet',
                      onTap: () => _insertSnippet('\n• '),
                    ),
                  ],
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
                    label: 'Theme BG',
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

            if (_docType == 'Presentation')
              Container(
                height: 54,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                color: AppTheme.surfaceDark,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _slides.length + 1,
                  itemBuilder: (ctx, idx) {
                    if (idx == _slides.length) {
                      return GestureDetector(
                        onTap: _addNewSlide,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          margin: const EdgeInsets.only(left: 4),
                          decoration: BoxDecoration(
                            color: const Color(0x1F38BDF8),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: const Color(0xFF38BDF8)
                                    .withValues(alpha: 0.5)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.add_rounded,
                                  size: 16, color: Color(0xFF38BDF8)),
                              SizedBox(width: 4),
                              Text(
                                'Add Slide',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF38BDF8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    final active = idx == _activeSlideIndex;
                    return GestureDetector(
                      onTap: () => _switchToSlide(idx),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: active
                              ? AppTheme.brandBlue
                              : AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: active
                                ? const Color(0xFF38BDF8)
                                : AppTheme.cardBorder,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            'Slide ${idx + 1}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: active
                                  ? Colors.white
                                  : AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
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
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: Color(_textColorValue),
                        fontFamily: _fontFamily == 'mono'
                            ? 'monospace'
                            : (_fontFamily == 'serif' ? 'serif' : null),
                      ),
                      decoration: const InputDecoration(
                        hintText: 'File Name (Auto-generates if left blank)...',
                        hintStyle: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMuted,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                    const Divider(color: AppTheme.cardBorder, height: 14),

                    if (_docType == 'Sheet')
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.vertical,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Table(
                              defaultColumnWidth: const FixedColumnWidth(118),
                              border: TableBorder.all(
                                color: const Color(0xFF38BDF8)
                                    .withValues(alpha: 0.35),
                                width: 1,
                              ),
                              children:
                                  List.generate(_sheetRows.length, (rIdx) {
                                final row = _sheetRows[rIdx];
                                final isHeader = rIdx == 0;
                                return TableRow(
                                  decoration: BoxDecoration(
                                    color: isHeader
                                        ? const Color(0x2E0D6EFD)
                                        : Colors.transparent,
                                  ),
                                  children:
                                      List.generate(row.length, (cIdx) {
                                    return InkWell(
                                      onTap: () => _editSheetCell(rIdx, cIdx),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 11),
                                        child: Text(
                                          row[cIdx].isEmpty
                                              ? (isHeader ? 'Header' : '—')
                                              : row[cIdx],
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: isHeader
                                                ? FontWeight.w800
                                                : FontWeight.w500,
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
                        ),
                      )
                    else if (_docType == 'Presentation')
                      Expanded(
                        child: Column(
                          children: [
                            TextField(
                              controller: _slideTitleCtrl,
                              onChanged: (_) => _scheduleAutoSave(),
                              textAlign: _resolveTextAlign(),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFFBBF24),
                                fontFamily: _fontFamily == 'mono'
                                    ? 'monospace'
                                    : (_fontFamily == 'serif' ? 'serif' : null),
                              ),
                              decoration: InputDecoration(
                                hintText:
                                    'Slide ${_activeSlideIndex + 1} Heading...',
                                hintStyle: const TextStyle(
                                    color: AppTheme.textMuted, fontSize: 16),
                                border: InputBorder.none,
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _slideBodyCtrl,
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
                                      : (_fontFamily == 'serif'
                                          ? 'serif'
                                          : null),
                                ),
                                decoration: const InputDecoration(
                                  hintText:
                                      'Write slide bullet points & content...',
                                  hintStyle: TextStyle(
                                      color: AppTheme.textMuted, fontSize: 14),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Expanded(
                        child: TextField(
                          controller: _contentCtrl,
                          onChanged: (val) {
                            _recordUndo(val);
                            _scheduleAutoSave();
                          },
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
                                'Start writing your note, checklist ([ ]), or HTML/CSS/JS code...',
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

            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              color: AppTheme.surfaceDark,
              child: Text(
                _liveFooterStats(),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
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