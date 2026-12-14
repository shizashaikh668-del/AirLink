import 'package:flutter/material.dart';
import '../components/airlink_top_bar.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';
import '../models/transfer_record.dart';
import '../services/offline/p2p_service.dart';

class FilesPage extends StatefulWidget {
  const FilesPage({super.key});

  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  final P2PService _p2p = P2PService.instance;
  String _selectedCategory = 'All';

  static const List<String> _filters = [
    'All',
    'Videos',
    'Gallery',
    'Music',
    'Apps',
    'Docs',
  ];

  @override
  void initState() {
    super.initState();
    _p2p.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _p2p.removeListener(_onChanged);
    super.dispose();
  }

  String _iconForCategory(String cat) {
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

  Color _colorForCategory(String cat) {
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
        return const Color(0xFFEC4899);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _p2p.transferHistory;
    final items = _selectedCategory == 'All'
        ? all
        : all.where((r) => r.category == _selectedCategory).toList();

    return Scaffold(
      appBar: AirLinkTopBar(
        title: 'Files',
        actions: [
          if (all.isNotEmpty)
            IconButton(
              onPressed: () => _p2p.clearHistory(),
              icon: const Icon(Icons.delete_sweep_rounded, size: 21),
              tooltip: 'Clear History',
            ),
        ],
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
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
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

          // Files History List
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
                          'Saved to Download/AirLink automatically',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final rec = items[index];
                      final color = _colorForCategory(rec.category);
                      return Container(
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
                                  _iconForCategory(rec.category),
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
                                    '${TransferRecord.formatBytes(rec.fileSizeBytes)} • ${rec.isSent ? "Sent to" : "From"} ${rec.peerName}',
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
                                color: rec.isSent
                                    ? const Color(0x1F38BDF8)
                                    : AppTheme.statusGreenBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                rec.isSent ? 'SENT' : 'SAVED',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: rec.isSent
                                      ? const Color(0xFF38BDF8)
                                      : AppTheme.statusGreen,
                                ),
                              ),
                            ),
                          ],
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