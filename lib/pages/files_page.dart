import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../components/airlink_top_bar.dart';
import '../components/live_html_preview_page.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';
import '../models/transfer_record.dart';
import '../services/offline/p2p_service.dart';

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
  final P2PService _p2p = P2PService.instance;
  String _selectedCategory = 'All';

  static const List<String> _filters = [
    'All',
    'HTML / Code',
    'Gallery',
    'Videos',
    'Music',
    'Apps',
    'Docs',
  ];

  @override
  void initState() {
    super.initState();
    _p2p.addListener(_onChanged);
    FilesPage.resetSignal.addListener(_onResetRoot);
  }

  void _onResetRoot() {
    if (mounted) {
      setState(() => _selectedCategory = 'All');
    }
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _p2p.removeListener(_onChanged);
    FilesPage.resetSignal.removeListener(_onResetRoot);
    super.dispose();
  }

  bool _isCodeOrHtml(String name) {
    final lower = name.toLowerCase();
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

  String _iconForCategory(String cat, String fileName) {
    if (_isCodeOrHtml(fileName)) return AppIcons.docs;
    switch (cat) {
      case 'Videos':
        return AppIcons.videos;
      case 'Gallery':
        return AppIcons.gallery;
      case 'Music':
        return AppIcons.music;
      case 'Apps':
        return AppIcons.apps;
      default:
        return AppIcons.docs;
    }
  }

  Color _colorForCategory(String cat, String fileName) {
    if (_isCodeOrHtml(fileName)) return const Color(0xFFEC4899);
    switch (cat) {
      case 'Videos':
        return const Color(0xFF0D6EFD);
      case 'Gallery':
        return const Color(0xFF22C55E);
      case 'Music':
        return const Color(0xFFF59E0B);
      case 'Apps':
        return const Color(0xFF8B5CF6);
      default:
        return const Color(0xFF38BDF8);
    }
  }

  Future<void> _openRecord(TransferRecord rec) async {
    final file = File(rec.localPath);
    if (rec.localPath.isEmpty || !await file.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved location: Download/AirLink/${rec.fileName}',
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF1E293B),
        ),
      );
      return;
    }

    if (_isCodeOrHtml(rec.fileName)) {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LiveHtmlPreviewPage(
            filePath: file.path,
            fileName: rec.fileName,
          ),
        ),
      );
      return;
    }

    try {
      const channel = MethodChannel('com.sajid.airlink/media_viewer');
      await channel.invokeMethod('openFile', {
        'path': file.path,
        'mimeType': '*/*',
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved at: ${file.path}',
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF1E293B),
        ),
      );
    }
  }

  void _showQuickHtmlStudio() {
    final nameCtrl = TextEditingController(text: 'index.html');
    final codeCtrl = TextEditingController(
      text: '''<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <style>
    body { margin:0; height:100vh; display:flex; align-items:center; justify-content:center; background:#090D16; color:#38BDF8; font-family:sans-serif; }
    .card { padding:24px; border-radius:18px; border:1px solid #1E293B; background:#111827; text-align:center; }
  </style>
</head>
<body>
  <div class="card">
    <h2>AirLink Live HTML</h2>
    <p style="color:#94A3B8;">Offline Instant Preview Ready!</p>
  </div>
</body>
</html>''',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          14,
          18,
          MediaQuery.of(ctx).viewInsets.bottom + 22,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Quick HTML Scratchpad',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Write or paste HTML/CSS/JS and run Live Output offline',
                style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                decoration: InputDecoration(
                  labelText: 'File Name (e.g. demo.html)',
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
                controller: codeCtrl,
                maxLines: 7,
                style: const TextStyle(
                  color: Color(0xFFE2E8F0),
                  fontFamily: 'monospace',
                  fontSize: 12,
                ),
                decoration: InputDecoration(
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
                    final rawName = nameCtrl.text.trim().isEmpty
                        ? 'preview.html'
                        : nameCtrl.text.trim();
                    final fileName =
                        rawName.contains('.') ? rawName : '$rawName.html';
                    final dir = Directory(
                        '/storage/emulated/0/Download/AirLink/Projects');
                    if (!await dir.exists()) {
                      await dir.create(recursive: true);
                    }
                    final savedFile = File('${dir.path}/$fileName');
                    await savedFile.writeAsString(codeCtrl.text);

                    if (ctx.mounted) Navigator.pop(ctx);
                    if (!mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => LiveHtmlPreviewPage(
                          filePath: savedFile.path,
                          fileName: fileName,
                        ),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.brandBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.play_circle_fill_rounded, size: 19),
                  label: const Text(
                    'Save & Run Live Preview',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = _p2p.transferHistory;
    final items = _selectedCategory == 'All'
        ? all
        : (_selectedCategory == 'HTML / Code'
            ? all.where((r) => _isCodeOrHtml(r.fileName)).toList()
            : all.where((r) => r.category == _selectedCategory).toList());

    return Scaffold(
      appBar: AirLinkTopBar(
        title: 'Files Vault',
        actions: [
          IconButton(
            onPressed: _showQuickHtmlStudio,
            icon: const Icon(Icons.code_rounded,
                color: Color(0xFF38BDF8), size: 22),
            tooltip: 'Quick HTML Scratchpad',
          ),
          if (all.isNotEmpty)
            IconButton(
              onPressed: () => _p2p.clearHistory(),
              icon: const Icon(Icons.delete_sweep_rounded, size: 21),
              tooltip: 'Clear History',
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showQuickHtmlStudio,
        backgroundColor: AppTheme.brandBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.html_rounded, size: 22),
        label: const Text(
          'HTML Studio',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          // Category Filter Chips
          SizedBox(
            height: 48,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final label = _filters[index];
                final active = _selectedCategory == label;
                return GestureDetector(
                  onTap: () => setState(() => _selectedCategory = label),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: active ? AppTheme.brandBlue : AppTheme.surfaceDark,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: active ? AppTheme.brandBlue : AppTheme.cardBorder,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: active ? Colors.white : AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Files Vault List
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcons.svg(
                          AppIcons.files,
                          size: 42,
                          color: AppTheme.textMuted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _selectedCategory == 'All'
                              ? 'No Received or Sent Files Yet'
                              : 'No $_selectedCategory Files Yet',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Tap HTML Studio below to create & preview an HTML file offline',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 86),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final rec = items[index];
                      final color = _colorForCategory(rec.category, rec.fileName);
                      final isHtml = _isCodeOrHtml(rec.fileName);

                      return InkWell(
                        onTap: () => _openRecord(rec),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(13),
                          decoration: AppTheme.cardDecoration(radius: 14),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Center(
                                  child: AppIcons.svg(
                                    _iconForCategory(rec.category, rec.fileName),
                                    size: 20,
                                    color: color,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      rec.fileName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${TransferRecord.formatBytes(rec.fileSizeBytes)} Ã¢â‚¬Â¢ ${rec.isSent ? "Sent to" : "From"} ${rec.peerName}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isHtml
                                      ? const Color(0x26EC4899)
                                      : (rec.isSent
                                          ? const Color(0x1F38BDF8)
                                          : AppTheme.statusGreenBg),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  isHtml
                                      ? 'PREVIEW'
                                      : (rec.isSent ? 'SENT' : 'SAVED'),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: isHtml
                                        ? const Color(0xFFF472B6)
                                        : (rec.isSent
                                            ? const Color(0xFF38BDF8)
                                            : AppTheme.statusGreen),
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
        ],
      ),
    );
  }
}