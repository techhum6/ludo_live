import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

/// Every install subscribes to this topic, so one message from the Firebase
/// console (Messaging → target "Topic: all") reaches all players.
const String kPushTopicAll = 'all';

/// Runs in its own isolate when a message arrives while the app is closed or
/// in the background. Android shows "notification" messages by itself, so
/// there is nothing to do here; it only has to exist.
@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  await Firebase.initializeApp();
}

/// Firebase Cloud Messaging (push notifications).
class Push {
  Push._();

  /// Lets a message that arrives while the app is open show as a banner.
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();

  static bool _started = false;

  /// Call once, after runApp. Never throws: without Firebase the game still works.
  static Future<void> init() async {
    if (_started) return;
    _started = true;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
      final fm = FirebaseMessaging.instance;

      // Android 13+ asks the player once; older versions allow it already.
      await fm.requestPermission();
      await fm.subscribeToTopic(kPushTopicAll);

      // Android does not show a notification while the app is in front, so show a banner.
      FirebaseMessaging.onMessage.listen(_showBanner);
    } catch (e) {
      debugPrint('Push notifications unavailable: $e');
    }
  }

  static void _showBanner(RemoteMessage message) {
    final n = message.notification;
    final title = n?.title ?? message.data['title']?.toString();
    final body = n?.body ?? message.data['body']?.toString();
    if (title == null && body == null) return;
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF2A2170),
        duration: const Duration(seconds: 5),
        content: Row(children: [
          const Text('🎲', style: TextStyle(fontSize: 26)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (title != null)
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 15)),
              if (body != null) Text(body, style: const TextStyle(color: Colors.white70)),
            ]),
          ),
        ]),
      ));
  }
}
