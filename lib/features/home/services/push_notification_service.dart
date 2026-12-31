import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// FCM registration and foreground notification display for Android and iOS.
class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  static const bool enabled = bool.fromEnvironment(
    'ENABLE_PUSH_NOTIFICATIONS',
    defaultValue: false,
  );

  static const String _channelId = 'campus_opportunities';
  static const String _channelName = 'Campus Opportunities';

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  Future<void>? _initialization;

  /// Set by the signed-in home screen to open an opportunity after a tap.
  Future<void> Function(int opportunityId)? onOpportunityTap;

  Future<void> initialize() {
    if (!enabled || kIsWeb) return Future<void>.value();
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.denied) return;

    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _localNotifications.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (response) {
        _handleNotificationTap(response.payload);
      },
    );
    final androidNotifications = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidNotifications?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'Updates about campus opportunities.',
        importance: Importance.max,
      ),
    );

    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );

    FirebaseMessaging.onMessage.listen(_showForegroundNotification);
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _handleNotificationTap(message.data['opportunity_id']?.toString());
    });
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationTap(
        initialMessage.data['opportunity_id']?.toString(),
      );
    }
    FirebaseMessaging.instance.onTokenRefresh.listen(_saveTokenForCurrentUser);
  }

  void _handleNotificationTap(String? rawOpportunityId) {
    final opportunityId = int.tryParse(rawOpportunityId ?? '');
    if (opportunityId == null) return;
    onOpportunityTap?.call(opportunityId);
  }

  Future<void> registerCurrentDevice() async {
    if (!enabled || kIsWeb) return;
    try {
      await initialize();
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _saveTokenForCurrentUser(token);
      }
    } catch (_) {
      debugPrint('Push notifications could not be registered on this device.');
    }
  }

  Future<void> _saveTokenForCurrentUser(String token) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || token.isEmpty) return;

    final platform = switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => 'other',
    };

    try {
      await Supabase.instance.client.from('student_push_tokens').upsert({
        'student_id': user.id,
        'fcm_token': token,
        'platform': platform,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'fcm_token');
    } catch (_) {
      debugPrint('Push token could not be saved to the account.');
    }
  }

  Future<void> unregisterCurrentDevice() async {
    if (!enabled || kIsWeb) return;

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;

      await Supabase.instance.client
          .from('student_push_tokens')
          .delete()
          .eq('student_id', user.id)
          .eq('fcm_token', token);
    } catch (_) {
      debugPrint(
        'This device push token could not be removed from the account.',
      );
    }
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null || defaultTargetPlatform == TargetPlatform.iOS) {
      return;
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'Updates about campus opportunities.',
        importance: Importance.max,
        priority: Priority.high,
      ),
    );

    await _localNotifications.show(
      id: message.messageId.hashCode,
      title: notification.title ?? 'Campus Opportunities',
      body: notification.body ?? 'There is a new opportunity update.',
      notificationDetails: details,
      payload: message.data['opportunity_id']?.toString(),
    );
  }
}
