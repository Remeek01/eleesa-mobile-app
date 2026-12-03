import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

class NotificationService {
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static bool _listenerRegistered = false;

  static void registerForegroundListener() {
    if (_listenerRegistered) return;
    _listenerRegistered = true;

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final title = message.notification?.title ?? 'New ELEESA Notice';
      final body = message.notification?.body ?? '';

      messengerKey.currentState?.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              if (body.isNotEmpty)
                Text(
                  body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      );
    });
  }

  static Future<void> syncTopics({
    required String roleKey,
    String? level,
  }) async {
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);

    const roleTopics = [
      'hod',
      'lecturers',
      'students',
      'level_100',
      'level_200',
      'level_300',
      'level_400',
    ];
    for (final topic in roleTopics) {
      await messaging.unsubscribeFromTopic(topic);
    }

    await messaging.subscribeToTopic('all_users');

    final role = roleKey.trim().toLowerCase();
    if (role == 'hod') {
      await messaging.subscribeToTopic('hod');
      await messaging.subscribeToTopic('lecturers');
    } else if (role == 'lecturer' || role == 'staff') {
      await messaging.subscribeToTopic('lecturers');
    } else {
      await messaging.subscribeToTopic('students');
      if (level != null && level.trim().isNotEmpty) {
        final cleanLevel = level.replaceAll(RegExp(r'[^0-9]'), '');
        if (cleanLevel.isNotEmpty) {
          await messaging.subscribeToTopic('level_$cleanLevel');
        }
      }
    }
  }
}