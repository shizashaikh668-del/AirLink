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
      _NavItem(icon: AppIcons.home, label: 'Home'),
      _NavItem(icon: AppIcons.transfer, label: 'Transfer'),
      _NavItem(icon: AppIcons.files, label: 'Files'),
      _NavItem(icon: AppIcons.chats, label: 'Chats'),
      _NavItem(icon: AppIcons.settings, label: 'Settings'),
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

              return Expanded(
                child: InkWell(
                  onTap: () => onTap(index),
                  borderRadius: BorderRadius.circular(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        decoration: BoxDecoration(
                          color: isSelected ? const Color(0x1F0D6EFD) : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: AppIcons.svg(
                          item.icon,
                          size: 22,
                          color: isSelected ? AppTheme.brandBlue : AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? AppTheme.brandBlue : AppTheme.textSecondary,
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
  final String icon;
  final String label;

  _NavItem({required this.icon, required this.label});
}
