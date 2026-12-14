import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../components/airlink_top_bar.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';
import '../models/transfer_record.dart';
import '../services/offline/p2p_service.dart';

class TransferPage extends StatefulWidget {
  const TransferPage({super.key});

  @override
  State<TransferPage> createState() => _TransferPageState();
}

class _TransferPageState extends State<TransferPage> {
  final P2PService _p2p = P2PService.instance;
  bool _isPicking = false;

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
    super.dispose();
  }

  Future<void> _pickAndSend({FileType type = FileType.any, List<String>? extensions}) async {
    if (_isPicking) return;
    setState(() => _isPicking = true);

    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: type,
        allowedExtensions: extensions,
      );
      if (result == null || result.files.isEmpty) return;

      final files = result.files
          .where((f) => f.path != null && f.path!.isNotEmpty)
          .map((f) => File(f.path!))
          .toList();

      if (files.isEmpty) return;

      if (!_p2p.isConnected) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Connect to a nearby device on Home Radar first!'),
            backgroundColor: AppTheme.surfaceElevated,
          ),
        );
        return;
      }

      final count = await _p2p.sendFiles(files);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Shared $count file(s) with ${_p2p.connectedPeerName ?? "peer"}'),
          backgroundColor: AppTheme.surfaceElevated,
        ),
      );
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasks = _p2p.activeTasks;

    final quickPickers = [
      {
        'label': 'Videos / Movies',
        'icon': AppIcons.videos,
        'color': const Color(0xFF0D6EFD),
        'onTap': () => _pickAndSend(type: FileType.video),
      },
      {
        'label': 'Gallery Photos',
        'icon': AppIcons.gallery,
        'color': const Color(0xFF22C55E),
        'onTap': () => _pickAndSend(type: FileType.image),
      },
      {
        'label': 'Music / Audio',
        'icon': AppIcons.music,
        'color': const Color(0xFFF59E0B),
        'onTap': () => _pickAndSend(type: FileType.audio),
      },
      {
        'label': 'Apps (APK)',
        'icon': AppIcons.apps,
        'color': const Color(0xFF8B5CF6),
        'onTap': () => _pickAndSend(type: FileType.custom, extensions: ['apk', 'xapk']),
      },
      {
        'label': 'Documents',
        'icon': AppIcons.docs,
        'color': const Color(0xFFEC4899),
        'onTap': () => _pickAndSend(
              type: FileType.custom,
              extensions: ['pdf', 'doc', 'docx', 'zip', 'txt', 'xlsx'],
            ),
      },
    ];

    return Scaffold(
      appBar: const AirLinkTopBar(title: 'Transfer'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          // Connection Status Header Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: AppTheme.cardDecoration(radius: 18),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0x1F0D6EFD),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: AppIcons.svg(
                          AppIcons.transfer,
                          size: 24,
                          color: _p2p.isConnected
                              ? AppTheme.statusGreen
                              : AppTheme.brandBlue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _p2p.isConnected
                                ? 'Connected: ${_p2p.connectedPeerName ?? "Offline Peer"}'
                                : 'No Peer Connected',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _p2p.isConnected
                                ? 'Wi-Fi Direct Socket Ready • Auto-Receive ON'
                                : 'Pair two phones on Home Radar to send files offline',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _p2p.isConnected
                                  ? AppTheme.statusGreen
                                  : AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isPicking ? null : () => _pickAndSend(type: FileType.any),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.brandBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.upload_file_rounded, size: 20),
                    label: Text(
                      _isPicking ? 'Opening Picker...' : 'Select & Send Any Files',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Quick Category Pickers
          const Text(
            'Send by Category',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: quickPickers.map((item) {
              final color = item['color'] as Color;
              return InkWell(
                onTap: item['onTap'] as VoidCallback,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                  decoration: AppTheme.cardDecoration(radius: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcons.svg(item['icon'] as String, size: 17, color: color),
                      const SizedBox(width: 7),
                      Text(
                        item['label'] as String,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),

          // Live Transfer Queue
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Live Transfer Queue',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                '${tasks.length} item(s)',
                style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (tasks.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: AppTheme.cardDecoration(radius: 16),
              child: const Column(
                children: [
                  Icon(Icons.swap_vert_circle_outlined,
                      size: 36, color: AppTheme.textMuted),
                  SizedBox(height: 8),
                  Text(
                    'No active transfers yet',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Incoming files from connected peers download automatically here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                  ),
                ],
              ),
            )
          else
            ...tasks.map((task) {
              final pct = (task.progress * 100).toStringAsFixed(0);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: AppTheme.cardDecoration(radius: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          task.isSent
                              ? Icons.north_east_rounded
                              : Icons.south_west_rounded,
                          size: 18,
                          color: task.isSent
                              ? const Color(0xFF38BDF8)
                              : AppTheme.statusGreen,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            task.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$pct%',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.brandBlue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: task.progress,
                        minHeight: 6,
                        backgroundColor: AppTheme.surfaceElevated,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          task.status == 'Completed' || task.status == 'Sent'
                              ? AppTheme.statusGreen
                              : AppTheme.brandBlue,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${TransferRecord.formatBytes(task.totalBytes)} • ${task.status}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        if (task.speedMBps > 0)
                          Text(
                            '${task.speedMBps.toStringAsFixed(1)} MB/s',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.statusGreen,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}