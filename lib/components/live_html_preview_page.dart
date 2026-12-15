import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../core/app_theme.dart';

class LiveHtmlPreviewPage extends StatefulWidget {
  final String filePath;
  final String fileName;

  const LiveHtmlPreviewPage({
    super.key,
    required this.filePath,
    required this.fileName,
  });

  @override
  State<LiveHtmlPreviewPage> createState() => _LiveHtmlPreviewPageState();
}

class _LiveHtmlPreviewPageState extends State<LiveHtmlPreviewPage> {
  int _tabIndex = 0; // 0 = Live Output, 1 = Source Code
  String _rawContent = '';
  bool _isLoading = true;
  late final WebViewController _webController;

  bool get _isHtmlFile {
    final lower = widget.fileName.toLowerCase();
    return lower.endsWith('.html') || lower.endsWith('.htm');
  }

  @override
  void initState() {
    super.initState();
    _webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0A0F1A));
    _loadFile();
  }

  Future<void> _loadFile() async {
    try {
      final f = File(widget.filePath);
      if (await f.exists()) {
        final content = await f.readAsString();
        _rawContent = content;
        if (_isHtmlFile) {
          await _webController.loadHtmlString(content);
        } else {
          // Render Markdown / Code / JSON cleanly in dark reader view
          final escaped = content
              .replaceAll('&', '&amp;')
              .replaceAll('<', '&lt;')
              .replaceAll('>', '&gt;');
          final wrappedHtml = '''
<!DOCTYPE html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<style>
  body { background:#0B1120; color:#E2E8F0; font-family:monospace; padding:16px; margin:0; line-height:1.5; font-size:13px; }
  pre { white-space:pre-wrap; word-break:break-word; }
</style>
</head>
<body><pre>$escaped</pre></body>
</html>
''';
          await _webController.loadHtmlString(wrappedHtml);
        }
      } else {
        _rawContent = 'File not found on local storage: ${widget.filePath}';
      }
    } catch (e) {
      _rawContent = 'Unable to read file preview: $e';
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgBlack,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceDark,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.fileName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            Text(
              _isHtmlFile ? 'Offline Live HTML Preview' : 'Offline File & Code Reader',
              style: const TextStyle(
                fontSize: 10.5,
                color: AppTheme.statusGreen,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _rawContent));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Code copied to clipboard!',
                    style: TextStyle(color: Colors.white),
                  ),
                  backgroundColor: Color(0xFF1E293B),
                ),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 19),
            tooltip: 'Copy Code',
          ),
          IconButton(
            onPressed: _loadFile,
            icon: const Icon(Icons.refresh_rounded, size: 20),
            tooltip: 'Reload Preview',
          ),
        ],
      ),
      body: Column(
        children: [
          // Toggle Bar: Live Preview | Source Code
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            color: AppTheme.surfaceDark,
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _tabIndex = 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: _tabIndex == 0
                            ? AppTheme.brandBlue
                            : AppTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.play_circle_fill_rounded,
                              size: 16, color: Colors.white),
                          SizedBox(width: 6),
                          Text(
                            'Live Output',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _tabIndex = 1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: _tabIndex == 1
                            ? AppTheme.brandBlue
                            : AppTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.code_rounded,
                              size: 16, color: Colors.white),
                          SizedBox(width: 6),
                          Text(
                            'Source Code',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppTheme.brandBlue),
                  )
                : _tabIndex == 0
                    ? WebViewWidget(controller: _webController)
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: SelectableText(
                          _rawContent,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            color: Color(0xFFE2E8F0),
                            height: 1.45,
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}