import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'api.dart';

/// Push notifications: creates the sound channels and registers this phone for ride alerts.
class Push {
  static final FlutterLocalNotificationsPlugin _ln = FlutterLocalNotificationsPlugin();
  static bool _listening = false;

  static Future<void> init() async {
    try {
      await _ln.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
      final a = _ln.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await a?.createNotificationChannel(const AndroidNotificationChannel('ride_requests', 'Ride requests',
          description: 'New ride requests for drivers',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          sound: RawResourceAndroidNotificationSound('ride_bell')));
      await a?.createNotificationChannel(const AndroidNotificationChannel('ride_updates', 'Ride updates',
          description: 'Ride accepted and other updates',
          importance: Importance.high,
          playSound: true,
          sound: RawResourceAndroidNotificationSound('ride_accept')));
      await a?.createNotificationChannel(const AndroidNotificationChannel('chat', 'Chat messages',
          description: 'Messages from your captain or passenger', importance: Importance.high));
    } catch (_) {}
  }

  static Future<void> register() async {
    try {
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission();
      final t = await fm.getToken();
      if (t != null) await Api.I.post('device/token', {'token': t});
      if (!_listening) {
        _listening = true;
        fm.onTokenRefresh.listen((n) async {
          try {
            await Api.I.post('device/token', {'token': n});
          } catch (_) {}
        });
      }
    } catch (_) {}
  }
}
