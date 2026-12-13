import 'package:flutter/material.dart';
import 'components/navigation_shell.dart';
import 'core/app_constants.dart';
import 'core/app_theme.dart';
import 'core/identity_manager.dart';
import 'routes/app_routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await IdentityManager.init();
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
      initialRoute: AppRoutes.shell,
      routes: {
        AppRoutes.shell: (context) => const NavigationShell(),
      },
    );
  }
}
