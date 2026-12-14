import 'package:flutter/material.dart';
import 'screens/main_navigation_screen.dart';
import 'services/auth_service.dart';
import 'services/dynamic_localization_service.dart';
import 'services/privacy_consent_service.dart';
import 'theme/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DynamicLocalizationService.instance.init();
  await PrivacyConsentService.instance.load();
  await AuthService().initialize();
  runApp(const SilverLiningApp());
}

/// 🎨 Root Application Entry Point
class SilverLiningApp extends StatelessWidget {
  const SilverLiningApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: DynamicLocalizationService.instance,
      builder: (context, _) {
        return MaterialApp(
          title: DynamicLocalizationService.instance.translate('appTitle'),
          debugShowCheckedModeBanner: false,
          theme: ThemeData.dark().copyWith(
            scaffoldBackgroundColor: AppColors.background,
            colorScheme: const ColorScheme.dark(
              primary: AppColors.primary,
              secondary: AppColors.secondary,
              surface: AppColors.surface,
            ),
          ),
          home: const MainNavigationScreen(),
        );
      },
    );
  }
}
