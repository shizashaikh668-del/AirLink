import 'package:flutter/material.dart';
import '../pages/chats_page.dart';
import '../pages/files_page.dart';
import '../pages/home_page.dart';
import '../pages/profile_page.dart';
import '../pages/transfer_page.dart';
import 'bottom_nav_bar.dart';

class NavigationShell extends StatefulWidget {
  const NavigationShell({super.key});

  @override
  State<NavigationShell> createState() => _NavigationShellState();
}

class _NavigationShellState extends State<NavigationShell> {
  int _currentIndex = 0;

  void _setTab(int index) {
    if (index == 0) {
      HomePage.jumpToRadar();
    }
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(onSwitchTab: _setTab),
      const TransferPage(),
      const FilesPage(),
      const ChatsPage(),
      const ProfilePage(),
    ];

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != 0) {
          _setTab(0);
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: pages,
        ),
        bottomNavigationBar: BottomNavBar(
          currentIndex: _currentIndex,
          onTap: _setTab,
        ),
      ),
    );
  }
}