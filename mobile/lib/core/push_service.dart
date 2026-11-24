import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'store.dart';

const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
const _appId = String.fromEnvironment('FIREBASE_APP_ID');
const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
const pushConfigured =
    _apiKey != '' && _appId != '' && _senderId != '' && _projectId != '';
const _options = FirebaseOptions(
  apiKey: _apiKey,
  appId: _appId,
  messagingSenderId: _senderId,
  projectId: _projectId,
);
@pragma('vm:entry-point')
Future<void> backgroundOrderMessage(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
        ? null
        : _options,
  );
}

class PushService {
  PushService._();
  static PushService? instance;
  StreamSubscription<AuthState>? auth;
  StreamSubscription<String>? tokens;
  StreamSubscription<RemoteMessage>? opened;
  String? owner;
  void Function()? onForegroundMessage;
  StreamSubscription<RemoteMessage>? foreground;
  bool syncing = false;
  static Future<void> initialize() async {
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        const bool.fromEnvironment('IOS_FREE_DEVICE_TESTING')) {
      return;
    }
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS) ||
        (defaultTargetPlatform == TargetPlatform.android && !pushConfigured)) {
      return;
    }
    try {
      await Firebase.initializeApp(
        options: !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
            ? null
            : _options,
      );
      FirebaseMessaging.onBackgroundMessage(backgroundOrderMessage);
      instance = PushService._();
    } catch (_) {
      /* Ordering remains available if push is unavailable. */
    }
  }

  void start(void Function(Map<String, dynamic>) openOrders) {
    auth = db.auth.onAuthStateChange.listen((_) => sync());
    tokens = FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
      if (db.auth.currentUser != null) {
        try {
          await db.rpc<void>(
            'register_push_device',
            params: {'p_token': token},
          );
        } catch (_) {}
      }
    });
    foreground = FirebaseMessaging.onMessage.listen(
      (_) => onForegroundMessage?.call(),
    );
    opened = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      if (db.auth.currentUser != null) openOrders(message.data);
    });
    FirebaseMessaging.instance.getInitialMessage().then((m) {
      if (m != null && db.auth.currentUser != null) openOrders(m.data);
    });
    sync();
  }

  Future<void> sync() async {
    if (syncing) return;
    syncing = true;
    try {
      final user = db.auth.currentUser;
      if (user == null) {
        if (owner != null) await FirebaseMessaging.instance.deleteToken();
        owner = null;
        return;
      }
      final profile = await db
          .from('profiles')
          .select('order_updates')
          .eq('id', user.id)
          .single();
      if (profile['order_updates'] != true) return;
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
      if (token != null && db.auth.currentUser?.id == user.id) {
        await db.rpc<void>('register_push_device', params: {'p_token': token});
        owner = user.id;
      }
    } catch (_) {
      /* Retry on the next lifecycle refresh. */
    } finally {
      syncing = false;
    }
  }

  Future<void> unregister() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        for (var attempt = 0; attempt < 10; attempt++) {
          if (await FirebaseMessaging.instance.getAPNSToken() != null) break;
          await Future<void>.delayed(const Duration(seconds: 1));
        }
        if (await FirebaseMessaging.instance.getAPNSToken() == null) return;
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && db.auth.currentUser != null) {
        await db.rpc<void>('remove_push_device', params: {'p_token': token});
      }
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
    owner = null;
  }
}
