import 'package:flutter/material.dart';
import 'screens/announcements_screen.dart';
import 'screens/auth/login_screen.dart';
import 'theme/theme_controller.dart';
import 'widgets/electric_glass_nav.dart';

void main() {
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
          title: 'ELEESA Hub',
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