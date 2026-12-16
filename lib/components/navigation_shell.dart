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

  final List<GlobalKey<NavigatorState>> _navKeys = List.generate(
    5,
    (_) => GlobalKey<NavigatorState>(),
  );

  void _resetTabRoot(int index) {
    _navKeys[index].currentState?.popUntil((route) => route.isFirst);
    switch (index) {
      case 0:
        HomePage.jumpToRadar();
        break;
      case 1:
        TransferPage.resetToRoot();
        break;
      case 2:
        FilesPage.resetToRoot();
        break;
      case 3:
        ChatsPage.resetToRoot();
        break;
      case 4:
        ProfilePage.resetToRoot();
        break;
    }
  }

  void _setTab(int index) {
    _resetTabRoot(index);
    setState(() {
      _currentIndex = index;
    });
  }

  Widget _buildTabNavigator(int index, Widget rootPage) {
    return Navigator(
      key: _navKeys[index],
      onGenerateRoute: (_) => MaterialPageRoute(
        builder: (_) => rootPage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildTabNavigator(0, HomePage(onSwitchTab: _setTab)),
      _buildTabNavigator(1, const TransferPage()),
      _buildTabNavigator(2, const FilesPage()),
      _buildTabNavigator(3, const ChatsPage()),
      _buildTabNavigator(4, const ProfilePage()),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final currentNav = _navKeys[_currentIndex].currentState;
        if (currentNav != null && currentNav.canPop()) {
          currentNav.pop();
          return;
        }
        if (_currentIndex != 0) {
          _setTab(0);
          return;
        }
        HomePage.jumpToRadar();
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