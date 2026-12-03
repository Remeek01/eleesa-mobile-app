import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'screens/announcements_screen.dart';
import 'screens/auth/login_screen.dart';
import 'services/notification_service.dart';
import 'theme/theme_controller.dart';
import 'widgets/electric_glass_nav.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  NotificationService.registerForegroundListener();
  runApp(const EleesaApp());
}

class EleesaApp extends StatelessWidget {
  const EleesaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: eleesaTheme,
      builder: (context, _) {
        return MaterialApp(
          scaffoldMessengerKey: NotificationService.messengerKey,
          title: 'Eleesa_Umat',
          debugShowCheckedModeBanner: false,
          theme: eleesaTheme.buildThemeData(),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(eleesaTheme.fontScale),
              ),
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  fontFamily: eleesaTheme.fontFamily,
                  fontFamilyFallback: eleesaTheme.fontFamilyFallback,
                ),
                child: ElectricSparkOverlay(
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            );
          },
          home: const LoginScreen(),
          routes: {
            '/announcements': (context) => const AnnouncementsScreen(),
          },
        );
      },
    );
  }
}