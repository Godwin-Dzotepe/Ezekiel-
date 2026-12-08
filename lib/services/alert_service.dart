import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/app_user.dart';
import 'backend.dart';
import 'data_service.dart';
import 'notification_service.dart';

/// Shows phone notifications on the mobile app.
///
/// * While the app is open, it listens to Firestore and pops up a local
///   notification for every new alert/announcement meant for this user.
/// * It also registers for Firebase Cloud Messaging so that, when the
///   optional Cloud Function is deployed, alerts arrive even when the app is closed.
class AlertService {
  static final _local = FlutterLocalNotificationsPlugin();
  static StreamSubscription? _sub;
  static final Set<String> _seen = {};
  static bool _initialised = false;

  static const _channel = AndroidNotificationDetails(
    'campus_alerts',
    'Campus safety alerts',
    channelDescription: 'SOS alerts, incident updates and campus announcements',
    importance: Importance.max,
    priority: Priority.high,
  );

  static Future<void> _init() async {
    if (_initialised) return;
    _initialised = true;
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    await _local
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  static Future<void> start(AppUser user) async {
    if (kIsWeb) return;
    await stop();
    try {
      await _init();
    } catch (e) {
      debugPrint('Local notifications unavailable: $e');
    }
    final startedAt = DateTime.now().subtract(const Duration(seconds: 5));
    var first = true;
    _sub = NotificationService.forUser(user).listen((list) {
      for (final n in list) {
        if (_seen.contains(n.id)) continue;
        _seen.add(n.id);
        // On the first snapshot, only show items that are genuinely new.
        final isNew = n.createdAt == null || n.createdAt!.isAfter(startedAt);
        if (first && !isNew) continue;
        if (!isNew) continue;
        _local.show(
          id: n.id.hashCode & 0x7fffffff,
          title: n.title,
          body: n.body,
          notificationDetails: const NotificationDetails(android: _channel, iOS: DarwinNotificationDetails()),
        );
      }
      first = false;
    }, onError: (e) => debugPrint('Notification stream error: $e'));

    // Push notifications (works fully once the Cloud Function is deployed).
    if (Backend.demo) return;
    try {
      final fcm = FirebaseMessaging.instance;
      await fcm.requestPermission();
      await fcm.subscribeToTopic('all');
      if (user.isSecurity || user.isAdmin) {
        await fcm.subscribeToTopic('security');
      } else {
        await fcm.unsubscribeFromTopic('security');
      }
      final token = await fcm.getToken();
      if (token != null) await DataService.saveFcmToken(user.uid, token);
    } catch (e) {
      debugPrint('FCM setup skipped: $e');
    }
  }

  static Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }
}
