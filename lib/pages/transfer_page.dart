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

  /// Shared category selector so Home chips open Gallery / Music / Docs / Apps directly
  static final ValueNotifier<String> requestedCategory =
      ValueNotifier<String>('Gallery');

  static void openCategory(String category) {
    requestedCategory.value = category;
  }

  @override
  State<TransferPage> createState() => _TransferPageState();
}

class _TransferPageState extends State<TransferPage> {
  final P2PService _p2p = P2PService.instance;

  // Main Tabs: Gallery, Music, Docs, Apps, Queue
  String _activeTab = 'Gallery';
  // Gallery Sub-filters: All, Images, Videos (Latest first)
  String _galleryFilter = 'All';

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
    TransferPage.requestedCategory.addListener(_onExternalCategoryRequest);
    _loadCategoryContent(TransferPage.requestedCategory.value);
  }

  void _onExternalCategoryRequest() {
    if (!mounted) return;
    _loadCategoryContent(TransferPage.requestedCategory.value);
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    TransferPage.requestedCategory.removeListener(_onExternalCategoryRequest);
    _p2p.removeListener(_onUpdate);
    super.dispose();
  }

  Future<void> _loadCategoryContent(String tab, {String? gallerySubFilter}) async {
    final targetGalleryFilter = gallerySubFilter ?? _galleryFilter;
    setState(() {
      _activeTab = tab;
      _galleryFilter = targetGalleryFilter;
      _isLoadingMedia = true;
      _permissionDenied = false;
    });

    if (tab == 'Queue') {
      setState(() => _isLoadingMedia = false);
      return;
    }

    if (tab == 'Gallery') {
      // Triggers native Android "Allow all / Allow limited / Only this time" dialog
      final PermissionState ps = await PhotoManager.requestPermissionExtend();
      if (!ps.isAuth && !ps.hasAccess) {
        if (!mounted) return;
        setState(() {
          _isLoadingMedia = false;
          _permissionDenied = true;
        });
        return;
      }

      final RequestType requestType = switch (targetGalleryFilter) {
        'Images' => RequestType.image,
        'Videos' => RequestType.video,
        _ => RequestType.common, // All (Images + Videos together)
      };

      // Sort by createDate / modifiedDate descending so latest items appear first
      final filterOption = FilterOptionGroup(
        orders: [
          const OrderOption(type: OrderOptionType.createDate, asc: false),
          const OrderOption(type: OrderOptionType.updateDate, asc: false),
        ],
      );

      final albums = await PhotoManager.getAssetPathList(
        type: requestType,
        onlyAll: true,
        filterOption: filterOption,
      );

      if (albums.isNotEmpty) {
        final recentAssets = await albums.first.getAssetListPaged(
          page: 0,
          size: 200,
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

    // Request audio / storage runtime permission for Music, Docs, and Apps
    if (tab == 'Music') {
      final audioStatus = await Permission.audio.request();
      final storageStatus = await Permission.storage.request();
      if (audioStatus.isDenied &&
          audioStatus.isPermanentlyDenied &&
          storageStatus.isDenied) {
        if (!mounted) return;
        setState(() {
          _isLoadingMedia = false;
          _permissionDenied = true;
        });
        return;
      }
    } else {
      await [
        Permission.storage,
        Permission.manageExternalStorage,
      ].request();
    }

    final found = <File>[];
    final dirsToScan = <Directory>[
      Directory('/storage/emulated/0/Download'),
      Directory('/storage/emulated/0/Documents'),
      Directory('/storage/emulated/0/Music'),
      Directory('/storage/emulated/0/Recordings'),
      Directory('/storage/emulated/0/Bluetooth'),
      Directory('/storage/emulated/0/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Documents'),
      Directory('/storage/emulated/0/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Audio'),
    ];

    const musicExts = {'mp3', 'wav', 'aac', 'm4a', 'flac', 'ogg', 'opus'};
    const docExts = {
      'pdf',
      'doc',
      'docx',
      'xls',
      'xlsx',
      'ppt',
      'pptx',
      'txt',
      'csv',
      'zip',
      'rar',
    };
    const appExts = {'apk', 'xapk', 'apks'};

    for (final dir in dirsToScan) {
      try {
        if (await dir.exists()) {
          await for (final entity in dir.list(recursive: false, followLinks: false)) {
            if (entity is File) {
              final ext = entity.path.split('.').last.toLowerCase();
              if (tab == 'Music' && musicExts.contains(ext)) {
                found.add(entity);
              } else if (tab == 'Docs' && docExts.contains(ext)) {
                found.add(entity);
              } else if (tab == 'Apps' && appExts.contains(ext)) {
                found.add(entity);
              }
            }
          }
        }
      } catch (_) {}
    }

    // Sort internal storage files by latest modified first
    found.sort((a, b) {
      try {
        return b.lastModifiedSync().compareTo(a.lastModifiedSync());
      } catch (_) {
        return 0;
      }
    });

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

  String _formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _formatFileSize(File file) {
    try {
      return TransferRecord.formatBytes(file.lengthSync());
    } catch (_) {
      return '';
    }
  }

  Future<void> _sendSelectedItems() async {
    if (!_p2p.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Connect to a nearby phone on Home Radar first!',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Color(0xFF1E293B),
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
        content: Text(
          'Sending $count item(s) to ${_p2p.connectedPeerName ?? "peer"}',
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF1E293B),
      ),
    );
  }

  Future<void> _openStoragePickerFallback() async {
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
            'Connect to a nearby phone on Home Radar first!',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Color(0xFF1E293B),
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
      {'label': 'Gallery', 'icon': AppIcons.gallery, 'color': const Color(0xFF22C55E)},
      {'label': 'Music', 'icon': AppIcons.music, 'color': const Color(0xFFF59E0B)},
      {'label': 'Docs', 'icon': AppIcons.docs, 'color': const Color(0xFF38BDF8)},
      {'label': 'Apps', 'icon': AppIcons.apps, 'color': const Color(0xFF8B5CF6)},
      {'label': 'Queue', 'icon': AppIcons.transfer, 'color': const Color(0xFF60A5FA)},
    ];

    return Scaffold(
      appBar: AirLinkTopBar(
        title: 'Transfer',
        actions: [
          IconButton(
            onPressed: _openStoragePickerFallback,
            icon: const Icon(Icons.folder_open_rounded, size: 21),
            tooltip: 'Browse Internal Storage',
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
                'Send Now ($totalSelected)',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: Column(
        children: [
          // Connection Status Banner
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
                        : 'Select items below • Pair on Home Radar to send',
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

          // Main Category Pills: Gallery (First), Music, Docs, Apps, Queue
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

          // Gallery Sub-Categories: All | Images | Videos (Latest first)
          if (_activeTab == 'Gallery')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Row(
                children: ['All', 'Images', 'Videos'].map((sub) {
                  final selectedSub = _galleryFilter == sub;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => _loadCategoryContent('Gallery', gallerySubFilter: sub),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: selectedSub
                              ? const Color(0x260D6EFD)
                              : AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selectedSub
                                ? AppTheme.brandBlue
                                : AppTheme.cardBorder,
                          ),
                        ),
                        child: Text(
                          sub,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: selectedSub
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

          Expanded(child: _buildBodyContent()),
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
            'No active transfers yet.\nSelect items from Gallery, Music, Docs, or Apps and tap Send.',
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
              const Icon(Icons.lock_open_rounded,
                  size: 42, color: AppTheme.textMuted),
              const SizedBox(height: 10),
              Text(
                'Allow $_activeTab access to view internal storage items',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: () => _loadCategoryContent(_activeTab),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.brandBlue,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Ask Permission'),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: () => openAppSettings(),
                    child: const Text('App Settings'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (_activeTab == 'Gallery') {
      if (_mediaAssets.isEmpty) {
        return Center(
          child: Text(
            'No $_galleryFilter found in Gallery',
            style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
          ),
        );
      }

      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 85),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 6,
          mainAxisSpacing: 6,
        ),
        itemCount: _mediaAssets.length,
        itemBuilder: (context, index) {
          final asset = _mediaAssets[index];
          final selected = _selectedAssetIds.contains(asset.id);
          final isVideo = asset.type == AssetType.video;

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
                        child: Icon(
                          isVideo
                              ? Icons.videocam_outlined
                              : Icons.image_outlined,
                          color: AppTheme.textMuted,
                        ),
                      );
                    },
                  ),
                  if (isVideo)
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.74),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.play_arrow_rounded,
                                size: 12, color: Colors.white),
                            Text(
                              _formatDuration(asset.duration),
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

    // Music, Docs, and Apps (APK) in-app list
    if (_localDeviceFiles.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'No $_activeTab files found in quick folders',
              style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _openStoragePickerFallback,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.brandBlue,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.folder_open_rounded, size: 18),
              label: const Text('Browse Internal Storage'),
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
        final sizeText = _formatFileSize(file);
        final selected = _selectedFilePaths.contains(file.path);

        final IconData itemIcon = switch (_activeTab) {
          'Music' => Icons.music_note_rounded,
          'Docs' => Icons.description_rounded,
          _ => Icons.android_rounded,
        };
        final Color itemColor = switch (_activeTab) {
          'Music' => const Color(0xFFF59E0B),
          'Docs' => const Color(0xFF38BDF8),
          _ => const Color(0xFF8B5CF6),
        };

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
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: itemColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(itemIcon, color: itemColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      if (sizeText.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          sizeText,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ],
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