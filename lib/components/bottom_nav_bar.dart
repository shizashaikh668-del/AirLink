import 'package:flutter/material.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';

class BottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const BottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      _NavItem(svgIcon: AppIcons.home, label: 'Home'),
      _NavItem(svgIcon: AppIcons.transfer, label: 'Transfer'),
      _NavItem(
        materialIcon: Icons.note_alt_outlined,
        activeMaterialIcon: Icons.note_alt_rounded,
        label: 'Notes',
      ),
      _NavItem(svgIcon: AppIcons.chats, label: 'Chats'),
      _NavItem(
        materialIcon: Icons.person_outline_rounded,
        activeMaterialIcon: Icons.person_rounded,
        label: 'Profile',
      ),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.bgBlack,
        border: Border(
          top: BorderSide(color: AppTheme.cardBorder, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = currentIndex == index;
              final activeColor =
                  isSelected ? AppTheme.brandBlue : AppTheme.textSecondary;

              return Expanded(
                child: InkWell(
                  onTap: () => onTap(index),
                  borderRadius: BorderRadius.circular(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 4),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0x1F0D6EFD)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: item.svgIcon != null
                            ? AppIcons.svg(
                                item.svgIcon!,
                                size: 22,
                                color: activeColor,
                              )
                            : Icon(
                                isSelected
                                    ? (item.activeMaterialIcon ??
                                        item.materialIcon)
                                    : item.materialIcon,
                                size: 23,
                                color: activeColor,
                              ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: activeColor,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final String? svgIcon;
  final IconData? materialIcon;
  final IconData? activeMaterialIcon;
  final String label;

  _NavItem({
    this.svgIcon,
    this.materialIcon,
    this.activeMaterialIcon,
    required this.label,
  });
}