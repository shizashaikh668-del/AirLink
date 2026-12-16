import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import '../core/app_icons.dart';
import 'in_app_media_player.dart';
import '../core/app_theme.dart';
import '../models/transfer_record.dart';
import '../services/offline/p2p_service.dart';

class InlineMediaBrowser extends StatefulWidget {
  final String initialCategory; // 'Gallery', 'Music', 'Docs', 'Apps'
  final VoidCallback onCloseToRadar;
  final ValueChanged<int> onSwitchTab;

  const InlineMediaBrowser({
    super.key,
    required this.initialCategory,
    required this.onCloseToRadar,
    required this.onSwitchTab,
  });

  @override
  State<InlineMediaBrowser> createState() => _InlineMediaBrowserState();
}

class _InlineMediaBrowserState extends State<InlineMediaBrowser> {
  final P2PService _p2p = P2PService.instance;

  late String _activeCategory;
  String _galleryFilter = 'All'; // 'All', 'Images', 'Videos'

  bool _isLoading = false;
  bool _permissionDenied = false;

  List<AssetEntity> _mediaAssets = [];
  final Set<String> _selectedAssetIds = {};
  final Map<String, Uint8List?> _thumbCache = {};

  List<File> _localFiles = [];
  final Set<String> _selectedFilePaths = {};

  // Multi-select mode activates ONLY on long-press (press & hold)
  bool get _isSelectionMode =>
      _selectedAssetIds.isNotEmpty || _selectedFilePaths.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _activeCategory = widget.initialCategory;
    _p2p.addListener(_onUpdate);
    _loadContent(_activeCategory);
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _p2p.removeListener(_onUpdate);
    super.dispose();
  }

  Future<void> _loadContent(String category, {String? subFilter}) async {
    final targetSub = subFilter ?? _galleryFilter;
    setState(() {
      _activeCategory = category;
      _galleryFilter = targetSub;
      _isLoading = true;
      _permissionDenied = false;
    });

    if (category == 'Gallery') {
      final PermissionState ps = await PhotoManager.requestPermissionExtend();
      if (!ps.isAuth && !ps.hasAccess) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _permissionDenied = true;
        });
        return;
      }

      final RequestType requestType = switch (targetSub) {
        'Images' => RequestType.image,
        'Videos' => RequestType.video,
        _ => RequestType.common, // All (Images + Videos latest first)
      };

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
        final recent = await albums.first.getAssetListPaged(page: 0, size: 240);
        if (!mounted) return;
        setState(() {
          _mediaAssets = recent;
          _isLoading = false;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _mediaAssets = [];
          _isLoading = false;
        });
      }
      return;
    }

    // Music, Docs, Apps permissions
    if (category == 'Music') {
      final audioPerm = await Permission.audio.request();
      final storagePerm = await Permission.storage.request();
      if (audioPerm.isPermanentlyDenied && storagePerm.isDenied) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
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
              if (category == 'Music' && musicExts.contains(ext)) {
                found.add(entity);
              } else if (category == 'Docs' && docExts.contains(ext)) {
                found.add(entity);
              } else if (category == 'Apps' && appExts.contains(ext)) {
                found.add(entity);
              }
            }
          }
        }
      } catch (_) {}
    }

    found.sort((a, b) {
      try {
        return b.lastModifiedSync().compareTo(a.lastModifiedSync());
      } catch (_) {
        return 0;
      }
    });

    if (!mounted) return;
    setState(() {
      _localFiles = found;
      _isLoading = false;
    });
  }

  Future<Uint8List?> _getThumb(AssetEntity asset) async {
    if (_thumbCache.containsKey(asset.id)) {
      return _thumbCache[asset.id];
    }
    final bytes = await asset.thumbnailDataWithSize(
      const ThumbnailSize.square(260),
      quality: 80,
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

  void _toggleAssetSelection(String id) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedAssetIds.contains(id)) {
        _selectedAssetIds.remove(id);
      } else {
        _selectedAssetIds.add(id);
      }
    });
  }

  void _toggleFileSelection(String path) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedFilePaths.contains(path)) {
        _selectedFilePaths.remove(path);
      } else {
        _selectedFilePaths.add(path);
      }
    });
  }

  Future<void> _openMediaPreview(AssetEntity asset) async {
    final file = await asset.file;
    if (file == null || !await file.exists() || !mounted) return;

    if (asset.type == AssetType.video) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => InAppMediaPlayerPage(
            file: file,
            title: asset.title ?? file.uri.pathSegments.last,
            isAudio: false,
            onSendSingle: () async {
              Navigator.pop(context);
              await _sendDirectFiles([file]);
            },
          ),
        ),
      );
      return;
    }

    // Full-screen pinch-to-zoom Image Viewer inside AirLink
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _FullScreenZoomImageViewer(
          file: file,
          title: asset.title ?? file.uri.pathSegments.last,
          onSendSingle: () async {
            Navigator.pop(context);
            await _sendDirectFiles([file]);
          },
        ),
      ),
    );
  }

  Future<void> _openLocalFilePreview(File file) async {
    final ext = file.path.split('.').last.toLowerCase();
    if ({'mp3', 'wav', 'aac', 'm4a', 'flac', 'ogg', 'opus'}.contains(ext)) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => InAppMediaPlayerPage(
            file: file,
            title: file.uri.pathSegments.last,
            isAudio: true,
            onSendSingle: () async {
              Navigator.pop(context);
              await _sendDirectFiles([file]);
            },
          ),
        ),
      );
    } else if ({'apk', 'xapk', 'apks'}.contains(ext)) {
      // Show App info & Send / Install option sheet
      if (!mounted) return;
      showModalBottomSheet(
        context: context,
        backgroundColor: AppTheme.surfaceDark,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (ctx) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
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
              const SizedBox(height: 16),
              const Icon(Icons.android_rounded,
                  size: 44, color: Color(0xFF8B5CF6)),
              const SizedBox(height: 10),
              Text(
                file.uri.pathSegments.last,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Size: ${_formatFileSize(file)}',
                style: const TextStyle(
                    fontSize: 12, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _sendDirectFiles([file]);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.brandBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text(
                    'Send App via AirLink',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      await _openWithAndroidViewer(file.path, mimeType: '*/*');
    }
  }

  Future<void> _openWithAndroidViewer(String path,
      {required String mimeType}) async {
    try {
      const channel = MethodChannel('com.sajid.airlink/media_viewer');
      await channel.invokeMethod('openFile', {
        'path': path,
        'mimeType': mimeType,
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Ready: ${path.split('/').last} (Long press to select & send)',
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF1E293B),
        ),
      );
    }
  }

  Future<void> _sendDirectFiles(List<File> filesToSend) async {
    if (filesToSend.isEmpty) return;
    if (!_p2p.isConnected) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Connect to a nearby phone on Radar first to send!',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Color(0xFF1E293B),
        ),
      );
      return;
    }

    setState(() {
      _selectedAssetIds.clear();
      _selectedFilePaths.clear();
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
    widget.onSwitchTab(1);
  }

  Future<void> _sendSelectedItems() async {
    final filesToSend = <File>[];

    for (final asset in _mediaAssets) {
      if (_selectedAssetIds.contains(asset.id)) {
        final f = await asset.file;
        if (f != null && await f.exists()) {
          filesToSend.add(f);
        }
      }
    }

    for (final path in _selectedFilePaths) {
      final f = File(path);
      if (await f.exists()) {
        filesToSend.add(f);
      }
    }

    await _sendDirectFiles(filesToSend);
  }

  Future<void> _openStoragePickerFallback() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: true);
    if (result == null || result.files.isEmpty) return;
    final files = result.files
        .where((f) => f.path != null)
        .map((f) => File(f.path!))
        .toList();
    await _sendDirectFiles(files);
  }

  @override
  Widget build(BuildContext context) {
    final totalSelected = _selectedAssetIds.length + _selectedFilePaths.length;
    final categories = [
      (label: 'Gallery', icon: AppIcons.gallery, color: const Color(0xFF22C55E)),
      (label: 'Music', icon: AppIcons.music, color: const Color(0xFFF59E0B)),
      (label: 'Docs', icon: AppIcons.docs, color: const Color(0xFF38BDF8)),
      (label: 'Apps', icon: AppIcons.apps, color: const Color(0xFF8B5CF6)),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // First back clears selection if active; second back returns smoothly to Home Radar
        if (_isSelectionMode) {
          setState(() {
            _selectedAssetIds.clear();
            _selectedFilePaths.clear();
          });
        } else {
          widget.onCloseToRadar();
        }
      },
      child: Stack(
        children: [
          Column(
            children: [
              // Inline Top Navigation Bar with Back Arrow to Home Radar
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 14, 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () {
                        if (_isSelectionMode) {
                          setState(() {
                            _selectedAssetIds.clear();
                            _selectedFilePaths.clear();
                          });
                        } else {
                          widget.onCloseToRadar();
                        }
                      },
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: Colors.white, size: 22),
                      tooltip: 'Back to Radar',
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isSelectionMode
                                ? '$totalSelected Selected'
                                : _activeCategory,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            _isSelectionMode
                                ? 'Tap items to mark Ã¢â‚¬Â¢ Tap bottom-left icon to zoom/play'
                                : 'Tap to open/play Ã¢â‚¬Â¢ Press & hold 2s to select',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isSelectionMode)
                      TextButton(
                        onPressed: () => setState(() {
                          _selectedAssetIds.clear();
                          _selectedFilePaths.clear();
                        }),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            color: Color(0xFF60A5FA),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    else
                      IconButton(
                        onPressed: _openStoragePickerFallback,
                        icon: const Icon(Icons.folder_open_rounded,
                            color: AppTheme.textSecondary, size: 20),
                        tooltip: 'Browse All Folders',
                      ),
                  ],
                ),
              ),

              // Category Switcher Row: Gallery | Music | Docs | Apps
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: categories.map((cat) {
                    final active = _activeCategory == cat.label;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: GestureDetector(
                          onTap: () => _loadContent(cat.label),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: active
                                  ? AppTheme.brandBlue
                                  : AppTheme.surfaceDark,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: active
                                    ? AppTheme.brandBlue
                                    : AppTheme.cardBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppIcons.svg(
                                  cat.icon,
                                  size: 13,
                                  color: active ? Colors.white : cat.color,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  cat.label,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: active
                                        ? Colors.white
                                        : AppTheme.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              // Gallery Sub-Tabs: All | Images | Videos (Latest First)
              if (_activeCategory == 'Gallery')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(
                    children: ['All', 'Images', 'Videos'].map((sub) {
                      final selectedSub = _galleryFilter == sub;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () =>
                              _loadContent('Gallery', subFilter: sub),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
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

              const SizedBox(height: 6),

              // Main Content Area
              Expanded(child: _buildContentArea()),
            ],
          ),

          // Floating Bottom Send Button when items are marked
          if (_isSelectionMode)
            Positioned(
              right: 16,
              bottom: 16,
              child: FloatingActionButton.extended(
                onPressed: _sendSelectedItems,
                backgroundColor: AppTheme.brandBlue,
                foregroundColor: Colors.white,
                icon: const Icon(Icons.send_rounded, size: 19),
                label: Text(
                  'Send ($totalSelected)',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildContentArea() {
    if (_isLoading) {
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
                'Allow $_activeCategory permission to view internal storage items',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: () => _loadContent(_activeCategory),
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

    if (_activeCategory == 'Gallery') {
      if (_mediaAssets.isEmpty) {
        return Center(
          child: Text(
            'No $_galleryFilter found in Gallery',
            style: const TextStyle(
                fontSize: 13, color: AppTheme.textSecondary),
          ),
        );
      }

      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 86),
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
            // Normal Tap: if selection mode active -> toggle mark; otherwise open/play media
            onTap: () {
              if (_isSelectionMode) {
                _toggleAssetSelection(asset.id);
              } else {
                _openMediaPreview(asset);
              }
            },
            // Long Press (Press & Hold): enters multi-select mode & marks item
            onLongPress: () => _toggleAssetSelection(asset.id),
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

                  // Bottom-Left Corner Zoom / Play Icon (always accessible to view/play)
                  Positioned(
                    left: 5,
                    bottom: 5,
                    child: GestureDetector(
                      onTap: () => _openMediaPreview(asset),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isVideo
                                  ? Icons.play_arrow_rounded
                                  : Icons.zoom_in_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                            if (isVideo) ...[
                              const SizedBox(width: 2),
                              Text(
                                _formatDuration(asset.duration),
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),

                  if (selected)
                    Container(
                      color: AppTheme.brandBlue.withValues(alpha: 0.35),
                    ),

                  // Selection Circle appears ONLY after Long Press (Selection Mode)
                  if (_isSelectionMode)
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

    // Music, Docs, Apps list
    if (_localFiles.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'No $_activeCategory files found in quick folders',
              style: const TextStyle(
                  fontSize: 13, color: AppTheme.textSecondary),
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
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 86),
      itemCount: _localFiles.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final file = _localFiles[index];
        final name = file.uri.pathSegments.last;
        final sizeText = _formatFileSize(file);
        final selected = _selectedFilePaths.contains(file.path);

        final IconData itemIcon = switch (_activeCategory) {
          'Music' => Icons.music_note_rounded,
          'Docs' => Icons.description_rounded,
          _ => Icons.android_rounded,
        };
        final Color itemColor = switch (_activeCategory) {
          'Music' => const Color(0xFFF59E0B),
          'Docs' => const Color(0xFF38BDF8),
          _ => const Color(0xFF8B5CF6),
        };

        return GestureDetector(
          onTap: () {
            if (_isSelectionMode) {
              _toggleFileSelection(file.path);
            } else {
              _openLocalFilePreview(file);
            }
          },
          onLongPress: () => _toggleFileSelection(file.path),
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
                // Left Icon with bottom-left play/preview badge
                Stack(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: itemColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(itemIcon, color: itemColor, size: 21),
                    ),
                    Positioned(
                      left: 0,
                      bottom: 0,
                      child: GestureDetector(
                        onTap: () => _openLocalFilePreview(file),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Icon(
                            _activeCategory == 'Music'
                                ? Icons.play_arrow_rounded
                                : Icons.zoom_in_rounded,
                            size: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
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
                if (_isSelectionMode)
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected ? AppTheme.brandBlue : AppTheme.textMuted,
                  )
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: AppTheme.textMuted,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FullScreenZoomImageViewer extends StatelessWidget {
  final File file;
  final String title;
  final VoidCallback onSendSingle;

  const _FullScreenZoomImageViewer({
    required this.file,
    required this.title,
    required this.onSendSingle,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, color: Colors.white),
        ),
        actions: [
          TextButton.icon(
            onPressed: onSendSingle,
            icon: const Icon(Icons.send_rounded,
                size: 18, color: Color(0xFF60A5FA)),
            label: const Text(
              'Send',
              style: TextStyle(
                color: Color(0xFF60A5FA),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 4.5,
          child: Image.file(file, fit: BoxFit.contain),
        ),
      ),
    );
  }
}