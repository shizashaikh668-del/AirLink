import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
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

  // Tabs: Photos, Videos, Music, Apps, Queue
  String _activeTab = 'Photos';
  bool _isLoadingMedia = false;
  bool _permissionDenied = false;

  List<AssetEntity> _mediaAssets = [];
  final Set<String> _selectedAssetIds = {};
  final Map<String, Uint8List?> _thumbCache = {};

  List<File> _localDeviceFiles = [];
  final Set<String> _selectedFilePaths = {};

  @override
  void initState() {
    super.initState();
    _p2p.addListener(_onUpdate);
    _loadCategoryContent('Photos');
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _p2p.removeListener(_onUpdate);
    super.dispose();
  }

  Future<void> _loadCategoryContent(String tab) async {
    setState(() {
      _activeTab = tab;
      _isLoadingMedia = true;
      _permissionDenied = false;
    });

    if (tab == 'Queue') {
      setState(() => _isLoadingMedia = false);
      return;
    }

    if (tab == 'Photos' || tab == 'Videos') {
      final PermissionState ps = await PhotoManager.requestPermissionExtend();
      if (!ps.isAuth && !ps.hasAccess) {
        if (!mounted) return;
        setState(() {
          _isLoadingMedia = false;
          _permissionDenied = true;
        });
        return;
      }

      final requestType =
          tab == 'Photos' ? RequestType.image : RequestType.video;
      final albums = await PhotoManager.getAssetPathList(
        type: requestType,
        onlyAll: true,
      );

      if (albums.isNotEmpty) {
        final recentAssets = await albums.first.getAssetListPaged(
          page: 0,
          size: 120,
        );
        if (!mounted) return;
        setState(() {
          _mediaAssets = recentAssets;
          _isLoadingMedia = false;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _mediaAssets = [];
          _isLoadingMedia = false;
        });
      }
      return;
    }

    // Scan Download/AirLink & Download folder directly in-app for Music / Apps (APK)
    await [Permission.audio, Permission.storage].request();
    final found = <File>[];
    final dirsToScan = [
      Directory('/storage/emulated/0/Download'),
      Directory('/storage/emulated/0/Music'),
    ];

    for (final dir in dirsToScan) {
      try {
        if (await dir.exists()) {
          await for (final entity in dir.list(followLinks: false)) {
            if (entity is File) {
              final ext = entity.path.split('.').last.toLowerCase();
              if (tab == 'Music' &&
                  ['mp3', 'wav', 'aac', 'm4a', 'flac', 'ogg'].contains(ext)) {
                found.add(entity);
              } else if (tab == 'Apps' && ['apk', 'xapk'].contains(ext)) {
                found.add(entity);
              }
            }
          }
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _localDeviceFiles = found;
      _isLoadingMedia = false;
    });
  }

  Future<Uint8List?> _getThumb(AssetEntity asset) async {
    if (_thumbCache.containsKey(asset.id)) {
      return _thumbCache[asset.id];
    }
    final bytes = await asset.thumbnailDataWithSize(
      const ThumbnailSize.square(240),
      quality: 75,
    );
    _thumbCache[asset.id] = bytes;
    return bytes;
  }

  Future<void> _sendSelectedItems() async {
    if (!_p2p.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Connect to a nearby phone on Home Radar first!'),
          backgroundColor: AppTheme.surfaceElevated,
        ),
      );
      return;
    }

    final filesToSend = <File>[];

    for (final asset in _mediaAssets) {
      if (_selectedAssetIds.contains(asset.id)) {
        final file = await asset.file;
        if (file != null && await file.exists()) {
          filesToSend.add(file);
        }
      }
    }

    for (final path in _selectedFilePaths) {
      final f = File(path);
      if (await f.exists()) {
        filesToSend.add(f);
      }
    }

    if (filesToSend.isEmpty) return;

    setState(() {
      _selectedAssetIds.clear();
      _selectedFilePaths.clear();
      _activeTab = 'Queue';
    });

    final count = await _p2p.sendFiles(filesToSend);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Sending $count item(s) to ${_p2p.connectedPeerName ?? "peer"}'),
        backgroundColor: AppTheme.surfaceElevated,
      ),
    );
  }

  Future<void> _openDocumentBrowserFallback() async {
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
          content: Text('Connect to a nearby phone on Home Radar first!'),
          backgroundColor: AppTheme.surfaceElevated,
        ),
      );
      return;
    }
    setState(() => _activeTab = 'Queue');
    await _p2p.sendFiles(files);
  }

  @override
  Widget build(BuildContext context) {
    final totalSelected = _selectedAssetIds.length + _selectedFilePaths.length;
    final tabs = [
      {'label': 'Photos', 'icon': AppIcons.gallery, 'color': const Color(0xFF22C55E)},
      {'label': 'Videos', 'icon': AppIcons.videos, 'color': const Color(0xFF0D6EFD)},
      {'label': 'Music', 'icon': AppIcons.music, 'color': const Color(0xFFF59E0B)},
      {'label': 'Apps', 'icon': AppIcons.apps, 'color': const Color(0xFF8B5CF6)},
      {'label': 'Queue', 'icon': AppIcons.transfer, 'color': const Color(0xFF38BDF8)},
    ];

    return Scaffold(
      appBar: AirLinkTopBar(
        title: 'Transfer',
        actions: [
          IconButton(
            onPressed: _openDocumentBrowserFallback,
            icon: AppIcons.svg(AppIcons.docs, size: 20),
            tooltip: 'Browse Documents / Folders',
          ),
        ],
      ),
      floatingActionButton: totalSelected > 0
          ? FloatingActionButton.extended(
              onPressed: _sendSelectedItems,
              backgroundColor: AppTheme.brandBlue,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.send_rounded, size: 19),
              label: Text(
                'Send ($totalSelected)',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: Column(
        children: [
          // Compact Connection Banner
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: AppTheme.cardDecoration(radius: 14),
            child: Row(
              children: [
                Icon(
                  _p2p.isConnected
                      ? Icons.wifi_tethering_rounded
                      : Icons.sensors_off_rounded,
                  size: 18,
                  color: _p2p.isConnected
                      ? AppTheme.statusGreen
                      : AppTheme.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _p2p.isConnected
                        ? 'Connected: ${_p2p.connectedPeerName ?? "Offline Peer"}'
                        : 'Not connected • Select media below or pair on Home',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _p2p.isConnected
                          ? AppTheme.statusGreen
                          : AppTheme.textSecondary,
                    ),
                  ),
                ),
                if (totalSelected > 0)
                  GestureDetector(
                    onTap: () => setState(() {
                      _selectedAssetIds.clear();
                      _selectedFilePaths.clear();
                    }),
                    child: const Text(
                      'Clear',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF60A5FA),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // In-App Category Tabs (No external pop-up)
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              scrollDirection: Axis.horizontal,
              itemCount: tabs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final t = tabs[index];
                final label = t['label'] as String;
                final color = t['color'] as Color;
                final active = _activeTab == label;
                return GestureDetector(
                  onTap: () => _loadCategoryContent(label),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                    decoration: BoxDecoration(
                      color: active ? AppTheme.brandBlue : AppTheme.surfaceDark,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: active ? AppTheme.brandBlue : AppTheme.cardBorder,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcons.svg(
                          t['icon'] as String,
                          size: 14,
                          color: active ? Colors.white : color,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          label == 'Queue'
                              ? 'Queue (${_p2p.activeTasks.length})'
                              : label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: active ? Colors.white : AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Main In-App Media Browser Area
          Expanded(
            child: _buildBodyContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildBodyContent() {
    if (_activeTab == 'Queue') {
      final tasks = _p2p.activeTasks;
      if (tasks.isEmpty) {
        return const Center(
          child: Text(
            'No active transfers yet.\nSelect Photos or Videos and tap Send.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
          ),
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 80),
        itemCount: tasks.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final task = tasks[index];
          final pct = (task.progress * 100).toStringAsFixed(0);
          return Container(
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
                Text(
                  '${TransferRecord.formatBytes(task.totalBytes)} • ${task.status}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    if (_isLoadingMedia) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.brandBlue),
      );
    }

    if (_permissionDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.photo_library_outlined,
                  size: 42, color: AppTheme.textMuted),
              const SizedBox(height: 10),
              const Text(
                'Allow Gallery Permission to view Photos & Videos inside AirLink',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () => PhotoManager.openSetting(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.brandBlue,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Grant Gallery Access'),
              ),
            ],
          ),
        ),
      );
    }

    if (_activeTab == 'Photos' || _activeTab == 'Videos') {
      if (_mediaAssets.isEmpty) {
        return Center(
          child: Text(
            'No $_activeTab found on device',
            style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
          ),
        );
      }

      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 85),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 6,
          mainAxisSpacing: 6,
        ),
        itemCount: _mediaAssets.length,
        itemBuilder: (context, index) {
          final asset = _mediaAssets[index];
          final selected = _selectedAssetIds.contains(asset.id);

          return GestureDetector(
            onTap: () {
              setState(() {
                if (selected) {
                  _selectedAssetIds.remove(asset.id);
                } else {
                  _selectedAssetIds.add(asset.id);
                }
              });
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FutureBuilder<Uint8List?>(
                    future: _getThumb(asset),
                    builder: (context, snapshot) {
                      if (snapshot.hasData && snapshot.data != null) {
                        return Image.memory(
                          snapshot.data!,
                          fit: BoxFit.cover,
                        );
                      }
                      return Container(
                        color: AppTheme.surfaceElevated,
                        child: const Icon(
                          Icons.image_outlined,
                          color: AppTheme.textMuted,
                        ),
                      );
                    },
                  ),
                  if (_activeTab == 'Videos')
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.play_arrow_rounded,
                                size: 12, color: Colors.white),
                            Text(
                              '${asset.duration}s',
                              style: const TextStyle(
                                fontSize: 9.5,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (selected)
                    Container(
                      color: AppTheme.brandBlue.withValues(alpha: 0.35),
                    ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected
                            ? AppTheme.brandBlue
                            : Colors.black.withValues(alpha: 0.55),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: selected
                          ? const Icon(Icons.check_rounded,
                              size: 14, color: Colors.white)
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    // Music / Apps (APK) in-app list
    if (_localDeviceFiles.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'No $_activeTab found in Downloads',
              style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: _openDocumentBrowserFallback,
              child: const Text('Browse All Folders'),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 85),
      itemCount: _localDeviceFiles.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final file = _localDeviceFiles[index];
        final name = file.uri.pathSegments.last;
        final selected = _selectedFilePaths.contains(file.path);
        return GestureDetector(
          onTap: () {
            setState(() {
              if (selected) {
                _selectedFilePaths.remove(file.path);
              } else {
                _selectedFilePaths.add(file.path);
              }
            });
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF10243E) : AppTheme.surfaceDark,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: selected ? AppTheme.brandBlue : AppTheme.cardBorder,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _activeTab == 'Music'
                      ? Icons.music_note_rounded
                      : Icons.android_rounded,
                  color: _activeTab == 'Music'
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF8B5CF6),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? AppTheme.brandBlue : AppTheme.textMuted,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}