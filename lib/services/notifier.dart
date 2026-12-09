import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'inbox_service.dart';

/// Local notifications for AI matches and claim results.
class Notifier {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'matches',
      'Matches & claims',
      channelDescription: 'Possible matches for your reports and ownership claims',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static Future<void> init() async {
    if (_ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    );
    _ready = true;
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Whether notifications may be shown (true where it can't be checked).
  static Future<bool> isEnabled() async {
    await init();
    try {
      return await _android?.areNotificationsEnabled() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Asks for permission on Android 13+ (no-op elsewhere).
  static Future<void> requestPermission() async {
    await init();
    await _android?.requestNotificationsPermission();
  }

  static Future<void> show(String key, String title, String body) async {
    await init();
    // Sent before, e.g. on this account before the app was reinstalled: the
    // inbox remembers it even when the app's local memory was wiped.
    if (await InboxService.instance.has(key)) return;
    await _plugin.show(id: key.hashCode & 0x7fffffff, title: title, body: body, notificationDetails: _details);
    await InboxService.instance.add(key, title, body);
  }
}
