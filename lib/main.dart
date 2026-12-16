import 'package:flutter/material.dart';
import 'components/navigation_shell.dart';
import 'components/voice_call_overlay.dart';
import 'core/app_constants.dart';
import 'core/app_theme.dart';
import 'core/identity_manager.dart';
import 'routes/app_routes.dart';
import 'services/offline/notification_service.dart';
import 'services/offline/p2p_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await IdentityManager.init();
  await P2PService.instance.loadLocalStorage();
  await NotificationService.init();
  runApp(const AirLinkApp());
}

class AirLinkApp extends StatelessWidget {
  const AirLinkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      builder: (context, child) => VoiceCallOverlay(
        child: child ?? const SizedBox.shrink(),
      ),
      initialRoute: AppRoutes.shell,
      routes: {
        AppRoutes.shell: (context) => const NavigationShell(),
      },
    );
  }
}