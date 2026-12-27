import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'supabase_bootstrap.dart';

@pragma('vm:entry-point')
Future<void> gapinoFirebaseBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
  } catch (_) {
    return;
  }
}

/// FCM registration is optional until the owner adds the Firebase Android
/// configuration. Tokens are associated with the authenticated Supabase user.
class PushNotificationsService {
  PushNotificationsService._();
  static final PushNotificationsService instance = PushNotificationsService._();

  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<String>? _tokenSubscription;
  String? _registeredToken;
  bool _ready = false;

  String get _platform => switch (defaultTargetPlatform) {
    TargetPlatform.android => 'android',
    TargetPlatform.iOS => 'ios',
    _ => 'web',
  };

  Future<void> initialize() async {
    if (_ready || !SupabaseBootstrap.isInitialized) return;
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('gapino_notifications') ?? true)) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(gapinoFirebaseBackgroundHandler);
      await FirebaseMessaging.instance.setAutoInitEnabled(true);
      _ready = true;
    } catch (_) {
      // No google-services.json / Firebase project yet: app remains usable.
      return;
    }
    _authSubscription = SupabaseBootstrap.client.auth.onAuthStateChange.listen((event) {
      final userId = event.session?.user.id;
      if (userId != null) unawaited(_registerForUser(userId));
    });
    _tokenSubscription = FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      _registeredToken = token;
      final userId = SupabaseBootstrap.client.auth.currentUser?.id;
      if (userId != null) unawaited(_saveToken(userId, token));
    });
    final userId = SupabaseBootstrap.client.auth.currentUser?.id;
    if (userId != null) await _registerForUser(userId);
  }

  Future<void> _registerForUser(String userId, {bool requestPermission = false}) async {
    if (!_ready || SupabaseBootstrap.client.auth.currentUser?.id != userId) return;
    try {
      final settings = requestPermission
          ? await FirebaseMessaging.instance.requestPermission(
              alert: true, badge: true, sound: true,
            )
          : await FirebaseMessaging.instance.getNotificationSettings();
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      _registeredToken = token;
      await _saveToken(userId, token);
    } catch (_) {
      // Push registration failure must not block messaging or sign-in.
    }
  }

  Future<void> _saveToken(String userId, String token) async {
    if (SupabaseBootstrap.client.auth.currentUser?.id != userId) return;
    await SupabaseBootstrap.client.rpc('register_gapino_push_token', params: {
      'p_token': token,
      'p_platform': _platform,
    });
    if (SupabaseBootstrap.client.auth.currentUser?.id != userId) return;
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('gapino_notifications', enabled);
    if (!enabled) {
      await unregisterCurrentDevice();
      if (_ready) await FirebaseMessaging.instance.setAutoInitEnabled(false);
      return;
    }
    if (!_ready) await initialize();
    if (_ready) {
      await FirebaseMessaging.instance.setAutoInitEnabled(true);
      final userId = SupabaseBootstrap.client.auth.currentUser?.id;
      if (userId != null) await _registerForUser(userId, requestPermission: true);
    }
  }

  Future<void> unregisterCurrentDevice() async {
    final userId = SupabaseBootstrap.client.auth.currentUser?.id;
    if (!_ready || userId == null) return;
    try {
      final token = _registeredToken ?? await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      await SupabaseBootstrap.client.rpc('unregister_gapino_push_token', params: {
        'p_token': token,
      });
      _registeredToken = null;
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {
      // A stale token is harmless; next authenticated registration rebinds it.
    }
  }

  Future<void> dispose() async {
    await _authSubscription?.cancel();
    await _tokenSubscription?.cancel();
    _authSubscription = null;
    _tokenSubscription = null;
  }
}
