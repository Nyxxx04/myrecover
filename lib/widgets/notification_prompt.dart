import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notifier.dart';
import '../theme.dart';

const _askedKey = 'notification_prompt_shown';

/// Says why MyRecover wants notifications before Android's own prompt
/// appears, so new users understand what they would miss. Shown once, and only
/// while notifications are off.
Future<void> askForNotifications(BuildContext context) async {
  if (await Notifier.isEnabled()) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_askedKey) ?? false) return;
    await prefs.setBool(_askedKey, true);
  } catch (_) {
    // Storage unavailable: ask anyway this time.
  }
  if (!context.mounted) return;
  final turnOn = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: Icon(Icons.notifications_active_outlined, size: 36, color: context.brandText),
      title: const Text('Get alerts about your items'),
      content: const Text(
        'MyRecover tells you when someone finds an item that looks like yours, '
        'and when the admin decides on your claim. Turn on notifications so you don\'t miss them.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Turn on'),
        ),
      ],
    ),
  );
  if (turnOn == true) await Notifier.requestPermission();
}
