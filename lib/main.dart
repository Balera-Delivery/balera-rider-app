import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'constants/app_colors.dart';
import 'screens/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'l10n/app_strings.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/push_notification_service.dart';

/// Lets services (outside any screen) open the login page when the session expires.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
bool _handlingExpiredSession = false;

Future<void> _onSessionExpired() async {
  if (_handlingExpiredSession || !AuthService().isLoggedIn) return;
  _handlingExpiredSession = true;
  await AuthService().logout();
  final nav = appNavigatorKey.currentState;
  if (nav != null && nav.mounted) {
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
    ScaffoldMessenger.maybeOf(nav.context)?.showSnackBar(
      const SnackBar(content: Text('Your session ended. Please sign in again.')),
    );
  }
  _handlingExpiredSession = false;
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );
  // Push notifications (Firebase). Safe if unavailable (e.g. running in Chrome).
  await PushNotificationService.initialize();
  ApiClient.onSessionExpired = _onSessionExpired;
  await AppStrings.instance.load(); // saved language (English / Afaan Oromoo / Amharic)
  await AuthService().init();
  // Already logged in: make sure this phone receives job notifications
  PushNotificationService.registerDevice(AuthService());
  runApp(const BaleraRiderApp());
}

class BaleraRiderApp extends StatelessWidget {
  const BaleraRiderApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Rebuild every screen when the rider changes the language
    return ListenableBuilder(
      listenable: AppStrings.instance,
      builder: (context, _) => MaterialApp(
      title: 'Balera Rider',
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          secondary: AppColors.success,
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: AppColors.textPrimary),
          titleTextStyle: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.border),
          ),
        ),
      ),
      home: const SplashScreen(),
    ),
    );
  }
}
