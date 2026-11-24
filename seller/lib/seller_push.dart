import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'seller_auth.dart';

@pragma('vm:entry-point')
Future<void> sellerBackgroundMessage(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class SellerPush {
  StreamSubscription<String>? tokens;
  StreamSubscription<RemoteMessage>? opened;
  bool disposed = false;
  static Future<void> unregister() async {
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        const bool.fromEnvironment('IOS_FREE_DEVICE_TESTING')) {
      return;
    }
    if (Firebase.apps.isEmpty) return;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        for (var attempt = 0; attempt < 10; attempt++) {
          if (await FirebaseMessaging.instance.getAPNSToken() != null) break;
          await Future<void>.delayed(const Duration(seconds: 1));
        }
        if (await FirebaseMessaging.instance.getAPNSToken() == null) return;
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await db.rpc('remove_seller_push_device', params: {'p_token': token});
      }
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
  }

  Future<void> start(String locale, void Function(String) open) async {
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        const bool.fromEnvironment('IOS_FREE_DEVICE_TESTING')) {
      return;
    }
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    final owner = db.auth.currentUser?.id;
    try {
      await Firebase.initializeApp();
      if (disposed) return;
      FirebaseMessaging.onBackgroundMessage(sellerBackgroundMessage);
      Future<void> register(String token) async {
        if (disposed || db.auth.currentUser?.id != owner) return;
        try {
          await db
              .rpc(
                'register_seller_push_device',
                params: {'p_token': token, 'p_locale': locale},
              )
              .timeout(const Duration(seconds: 15));
        } catch (_) {
          /* Retried on the next app launch. */
        }
      }

      void route(RemoteMessage message) {
        final id = message.data['notification_id'];
        if (!disposed && db.auth.currentUser?.id == owner && id is String) {
          open(id);
        }
      }

      tokens = FirebaseMessaging.instance.onTokenRefresh.listen(register);
      opened = FirebaseMessaging.onMessageOpenedApp.listen(route);
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) route(initial);
      final permission = await FirebaseMessaging.instance.requestPermission();
      if (permission.authorizationStatus != AuthorizationStatus.authorized &&
          permission.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        for (var attempt = 0; attempt < 10; attempt++) {
          if (await FirebaseMessaging.instance.getAPNSToken() != null) break;
          await Future<void>.delayed(const Duration(seconds: 1));
        }
        if (await FirebaseMessaging.instance.getAPNSToken() == null) return;
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await register(token);
    } catch (_) {
      /* Push must never block seller login. */
    }
  }

  void dispose() {
    disposed = true;
    tokens?.cancel();
    opened?.cancel();
  }
}
