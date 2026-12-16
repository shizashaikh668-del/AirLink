import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../components/airlink_top_bar.dart';
import '../components/live_html_preview_page.dart';
import '../components/qr_connect_sheet.dart';
import '../core/app_theme.dart';
import '../models/transfer_record.dart';
import '../services/offline/p2p_service.dart';

class TransferPage extends StatefulWidget {
  const TransferPage({super.key});

  static final ValueNotifier<String> requestedCategory =
      ValueNotifier<String>('Active Queue');

  static final ValueNotifier<int> resetSignal = ValueNotifier<int>(0);

  static void resetToRoot() {
    resetSignal.value++;
  }

  static void openCategory(String category) {
    requestedCategory.value = category;
  }

  @override
  State<TransferPage> createState() => _TransferPageState();
}

class _TransferPageState extends State<TransferPage> {
  final P2PService _p2p = P2PService.instance;

  // Main switcher: 0 = Active Queue, 1 = History
  int _sectionIndex = 0;
  // History filter: 'All', 'Sent', 'Received'
  String _historyFilter = 'All';

  @override
  void initState() {
    super.initState();
    _p2p.addListener(_onUpdate);
    TransferPage.resetSignal.addListener(_onResetRoot);
  }

  void _onResetRoot() {
    if (mounted) {
      setState(() {
        _sectionIndex = 0;
        _historyFilter = 'All';
      });
    }
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _p2p.removeListener(_onUpdate);
    TransferPage.resetSignal.removeListener(_onResetRoot);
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

  IconData _iconForFile(String name) {
    final ext = name.split('.').last.toLowerCase();
    if ({'jpg', 'jpeg', 'png', 'webp', 'gif', 'heic'}.contains(ext)) {
      return Icons.image_rounded;
    }
    if ({'mp4', 'mkv', 'mov', 'avi', 'webm'}.contains(ext)) {
      return Icons.videocam_rounded;
    }
    if ({'mp3', 'wav', 'aac', 'm4a', 'flac', 'ogg'}.contains(ext)) {
      return Icons.music_note_rounded;
    }
    if ({'apk', 'xapk', 'apks'}.contains(ext)) {
      return Icons.android_rounded;
    }
    if (_isCodeOrHtml(name)) {
      return Icons.code_rounded;
    }
    return Icons.insert_drive_file_rounded;
  }

  Color _colorForFile(String name) {
    final ext = name.split('.').last.toLowerCase();
    if ({'jpg', 'jpeg', 'png', 'webp', 'gif', 'heic'}.contains(ext)) {
      return const Color(0xFF22C55E);
    }
    if ({'mp4', 'mkv', 'mov', 'avi', 'webm'}.contains(ext)) {
      return const Color(0xFF38BDF8);
    }
    if ({'mp3', 'wav', 'aac', 'm4a', 'flac', 'ogg'}.contains(ext)) {
      return const Color(0xFFF59E0B);
    }
    if ({'apk', 'xapk', 'apks'}.contains(ext)) {
      return const Color(0xFFA855F7);
    }
    if (_isCodeOrHtml(name)) {
      return const Color(0xFFEC4899);
    }
    return const Color(0xFF60A5FA);
  }

  Future<void> _addFilesToQueue() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: true);
    if (result == null || result.files.isEmpty) return;

    final files = result.files
        .where((f) => f.path != null)
        .map((f) => File(f.path!))
        .toList();
    if (files.isEmpty) return;

    if (!_p2p.isConnected) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pair with a nearby phone on Home Radar or QR first to send!',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Color(0xFF1E293B),
        ),
      );
      return;
    }

    setState(() => _sectionIndex = 0);
    final count = await _p2p.sendFiles(files);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Added $count file(s) to live transfer queue',
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF1E293B),
      ),
    );
  }

  Future<void> _openOrPreviewRecord(TransferRecord item) async {
    final path = item.localPath;
    if (path.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'File path not available on disk',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Color(0xFF1E293B),
        ),
      );
      return;
    }

    final file = File(path);
    if (!await file.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved location: Download/AirLink/${item.fileName}',
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF1E293B),
        ),
      );
      return;
    }

    if (_isCodeOrHtml(item.fileName)) {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LiveHtmlPreviewPage(
            filePath: file.path,
            fileName: item.fileName,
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

  Future<void> _resendRecord(TransferRecord item) async {
    final file = File(item.localPath);
    if (!await file.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Original file was moved or deleted from storage',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Color(0xFF1E293B),
        ),
      );
      return;
    }

    if (!_p2p.isConnected) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Connect to a nearby phone first to resend!',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Color(0xFF1E293B),
        ),
      );
      return;
    }

    setState(() => _sectionIndex = 0);
    await _p2p.sendFiles([file]);
  }

  @override
  Widget build(BuildContext context) {
    final allTasks = _p2p.activeTasks;
    final runningTasks = allTasks
        .where((t) => t.status != 'Completed' && t.status != 'Sent')
        .toList();

    final historyRecords = _p2p.transferHistory.where((r) {
      if (_historyFilter == 'Sent') return r.isSent;
      if (_historyFilter == 'Received') return !r.isSent;
      return true;
    }).toList();

    int totalBytesAll = 0;
    int transferredBytesAll = 0;
    double liveSpeedMBps = 0.0;

    for (final t in runningTasks) {
      totalBytesAll += t.totalBytes;
      transferredBytesAll += (t.totalBytes * t.progress).round();
      if (t.speedMBps > liveSpeedMBps) {
        liveSpeedMBps = t.speedMBps;
      }
    }

    final double overallProgress = totalBytesAll > 0
        ? (transferredBytesAll / totalBytesAll).clamp(0.0, 1.0)
        : (runningTasks.isEmpty && allTasks.isNotEmpty ? 1.0 : 0.0);

    return Scaffold(
      appBar: AirLinkTopBar(
        title: 'Transfer Center',
        actions: [
          IconButton(
            onPressed: () => QrConnectSheet.show(context, initialTab: 0),
            icon: const Icon(Icons.qr_code_scanner_rounded, size: 21),
            tooltip: 'Pair via QR',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addFilesToQueue,
        backgroundColor: AppTheme.brandBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded, size: 21),
        label: const Text(
          'Add Files',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          // 1. Live Speed & Connection Dashboard Card
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _p2p.isConnected
                    ? const [Color(0x2E0D6EFD), Color(0x1422C55E)]
                    : const [Color(0xFF111927), Color(0xFF0D1420)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _p2p.isConnected
                    ? AppTheme.brandBlue.withValues(alpha: 0.5)
                    : AppTheme.cardBorder,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: (_p2p.isConnected
                                ? AppTheme.statusGreen
                                : const Color(0xFF38BDF8))
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _p2p.isConnected
                            ? Icons.bolt_rounded
                            : Icons.wifi_tethering_rounded,
                        color: _p2p.isConnected
                            ? AppTheme.statusGreen
                            : const Color(0xFF38BDF8),
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _p2p.isConnected
                                ? 'Linked: ${_p2p.connectedPeerName ?? "Offline Peer"}'
                                : (_p2p.isHosting
                                    ? 'Receive Hotspot Active'
                                    : 'Direct Wi-Fi Engine Ready'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            runningTasks.isNotEmpty
                                ? 'Speed: ${liveSpeedMBps > 0 ? "${liveSpeedMBps.toStringAsFixed(1)} MB/s" : "Syncing"} â€¢ ${(overallProgress * 100).toStringAsFixed(0)}%'
                                : 'Auto-Save: Download/AirLink',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () async {
                        if (_p2p.isHosting) {
                          QrConnectSheet.show(context, initialTab: 1);
                          return;
                        }
                        final ok =
                            await _p2p.prepareForTransfer(isReceiver: true);
                        if (!context.mounted) return;
                        if (ok) {
                          QrConnectSheet.show(context, initialTab: 1);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: _p2p.isHosting
                              ? AppTheme.statusGreenBg
                              : AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _p2p.isHosting
                                ? AppTheme.statusGreen
                                : AppTheme.cardBorder,
                          ),
                        ),
                        child: Text(
                          _p2p.isHosting ? 'Receiving' : 'Receive QR',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _p2p.isHosting
                                ? AppTheme.statusGreen
                                : const Color(0xFF38BDF8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (runningTasks.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: overallProgress,
                      minHeight: 6,
                      backgroundColor: Colors.black.withValues(alpha: 0.35),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF38BDF8),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // 2. Two-Tab Switcher: Active Queue | History
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _sectionIndex = 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _sectionIndex == 0
                            ? AppTheme.brandBlue
                            : AppTheme.surfaceDark,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _sectionIndex == 0
                              ? AppTheme.brandBlue
                              : AppTheme.cardBorder,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          'Active Queue (${runningTasks.length})',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _sectionIndex == 0
                                ? Colors.white
                                : AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _sectionIndex = 1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _sectionIndex == 1
                            ? AppTheme.brandBlue
                            : AppTheme.surfaceDark,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _sectionIndex == 1
                              ? AppTheme.brandBlue
                              : AppTheme.cardBorder,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          'History (${_p2p.transferHistory.length})',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _sectionIndex == 1
                                ? Colors.white
                                : AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // History Filter Chips: All | Sent | Received
          if (_sectionIndex == 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
              child: Row(
                children: ['All', 'Sent', 'Received'].map((f) {
                  final active = _historyFilter == f;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _historyFilter = f),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 13, vertical: 5),
                        decoration: BoxDecoration(
                          color: active
                              ? const Color(0x260D6EFD)
                              : AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: active
                                ? AppTheme.brandBlue
                                : AppTheme.cardBorder,
                          ),
                        ),
                        child: Text(
                          f,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: active
                                ? const Color(0xFF60A5FA)
                                : AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

          const SizedBox(height: 8),

          // 3. List Body
          Expanded(
            child: _sectionIndex == 0
                ? _buildActiveQueueList(runningTasks)
                : _buildHistoryList(historyRecords),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveQueueList(List<ActiveTransferTask> runningTasks) {
    if (runningTasks.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.swap_vert_circle_outlined,
                  size: 46, color: AppTheme.textMuted),
              SizedBox(height: 10),
              Text(
                'No Active Transfers Running',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Select photos, videos, music, or apps on Home â€” or tap + Add Files below to start.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 86),
      itemCount: runningTasks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final task = runningTasks[index];
        final pct = (task.progress * 100).toStringAsFixed(0);
        final iconColor = _colorForFile(task.fileName);

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.cardDecoration(radius: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(_iconForFile(task.fileName),
                        color: iconColor, size: 20),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${task.isSent ? "Sending" : "Receiving"} â€¢ ${TransferRecord.formatBytes(task.totalBytes)}${task.speedMBps > 0 ? " â€¢ ${task.speedMBps.toStringAsFixed(1)} MB/s" : ""}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$pct%',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF38BDF8),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: task.progress,
                  minHeight: 6,
                  backgroundColor: AppTheme.surfaceElevated,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppTheme.brandBlue,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHistoryList(List<TransferRecord> historyRecords) {
    if (historyRecords.isEmpty) {
      return Center(
        child: Text(
          'No $_historyFilter transfer history yet',
          style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 86),
      itemCount: historyRecords.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = historyRecords[index];
        final iconColor = _colorForFile(item.fileName);
        final isHtml = _isCodeOrHtml(item.fileName);

        return InkWell(
          onTap: () => _openOrPreviewRecord(item),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: AppTheme.cardDecoration(radius: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(_iconForFile(item.fileName),
                      color: iconColor, size: 20),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            item.isSent
                                ? Icons.north_east_rounded
                                : Icons.south_west_rounded,
                            size: 13,
                            color: item.isSent
                                ? const Color(0xFF38BDF8)
                                : AppTheme.statusGreen,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${item.isSent ? "Sent" : "Received"} â€¢ ${TransferRecord.formatBytes(item.fileSizeBytes)} â€¢ ${item.peerName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (isHtml)
                  IconButton(
                    onPressed: () => _openOrPreviewRecord(item),
                    icon: const Icon(Icons.play_circle_fill_rounded,
                        color: Color(0xFFEC4899), size: 21),
                    tooltip: 'Live Preview',
                  ),
                IconButton(
                  onPressed: () => _resendRecord(item),
                  icon: const Icon(Icons.send_rounded,
                      color: Color(0xFF60A5FA), size: 19),
                  tooltip: 'Resend File',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}