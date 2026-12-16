import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config/app_config.dart';
import 'config/theme.dart';
import 'firebase_options.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/login/login_screen.dart';
import 'screens/manager/manager_dashboard_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'services/auth_service.dart';
import 'services/push_notification_service.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // System automatically shows the notification; nothing else needed.
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppConfig.init();

  // Firebase/FCM have no implementation on Windows/Linux/macOS desktop.
  // Calling Firebase.initializeApp() there hangs before runApp() is reached,
  // so the window never appears. Skip on desktop; keep on Android/iOS/web.
  final isDesktop = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS);

  if (!isDesktop) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
      await PushNotificationService.init();
    } catch (e) {
      debugPrint('Firebase/push init failed (non-fatal): $e');
    }
  }

  runApp(const AromaPosApp());
}

class AromaPosApp extends StatelessWidget {
  const AromaPosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
      ],
      child: MaterialApp(
        title: 'Aroma POS',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const _RootRouter(),
        routes: {
          '/settings': (_) => const SettingsScreen(),
          '/login': (_) => const LoginScreen(),
        },
      ),
    );
  }
}

class _RootRouter extends StatefulWidget {
  const _RootRouter();
  @override
  State<_RootRouter> createState() => _RootRouterState();
}

class _RootRouterState extends State<_RootRouter> {
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkAuth());
  }

  Future<void> _checkAuth() async {
    final hasUrl = (AppConfig.serverUrl ?? '').isNotEmpty;
    final hasToken = (AppConfig.sessionToken ?? '').isNotEmpty;
    if (hasUrl && hasToken) {
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          await context.read<AuthService>().restoreSession();
          break;
        } catch (_) {
          if (attempt == 0) {
            await Future.delayed(const Duration(milliseconds: 800));
            continue;
          }
        }
      }
    }
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final hasUrl = (AppConfig.serverUrl ?? '').isNotEmpty;
    final auth = context.watch<AuthService>();
    if (!hasUrl) return const SettingsScreen(firstLaunch: true);
    if (!auth.isLoggedIn) return const LoginScreen();
    return auth.user!.isManager
        ? const ManagerDashboardScreen()
        : const DashboardScreen();
  }
}