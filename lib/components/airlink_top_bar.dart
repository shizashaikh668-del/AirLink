import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';
import '../core/identity_manager.dart';

class AirLinkTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showIdentityPill;
  final List<Widget>? actions;

  const AirLinkTopBar({
    super.key,
    this.title = 'AirLink',
    this.showIdentityPill = true,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final airLinkId = IdentityManager.airLinkId.isNotEmpty 
        ? IdentityManager.airLinkId 
        : 'AIR-0000-000';

    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: AppTheme.bgBlack,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 16,
      title: Row(
        children: [
          // Left: Brand Logo PNG & App Branding
          AppIcons.brandLogo(size: 34, borderRadius: 8),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppTheme.statusGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Text(
                    'Offline Ready',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.statusGreen,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),

          // Center/Middle: Copyable Identity Pill (AIR-XXXX-XXX)
          if (showIdentityPill)
            GestureDetector(
              onTap: () {
                Clipboard.setData(ClipboardData(text: airLinkId));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('ID Copied: $airLinkId'),
                    backgroundColor: AppTheme.brandBlue,
                    duration: const Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                    margin: const EdgeInsets.all(12),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceDark,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      airLinkId,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.copy,
                      size: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      actions: actions ?? [],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
