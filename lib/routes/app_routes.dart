import 'package:flutter/material.dart';

class AppRoutes {
  AppRoutes._();

  // Core Shell
  static const String shell = '/';

  // Main Tabs
  static const String home = '/home';
  static const String transfer = '/transfer';
  static const String files = '/files';
  static const String chats = '/chats';
  static const String settings = '/settings';

  // Sub Screens
  static const String qrScanner = '/qr-scanner';
  static const String groupRoom = '/group-room';
  static const String chatDetail = '/chat-detail';
  static const String callScreen = '/call-screen';

  /// Navigation Helper Methods
  static void navigateTo(BuildContext context, String routeName, {Object? arguments}) {
    Navigator.of(context).pushNamed(routeName, arguments: arguments);
  }

  static void replaceWith(BuildContext context, String routeName, {Object? arguments}) {
    Navigator.of(context).pushReplacementNamed(routeName, arguments: arguments);
  }

  static void goBack(BuildContext context, [Object? result]) {
    Navigator.of(context).pop(result);
  }
}
