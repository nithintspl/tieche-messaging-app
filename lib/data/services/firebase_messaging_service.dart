import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/navigation/app_routes.dart';

class FirebaseMessagingService {
  FirebaseMessagingService._();

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static GlobalKey<NavigatorState>? _navigatorKey;
  static bool _launchedFromNotification = false;
  static String _initialTargetRoute = AppRoutes.home;

  static const String _keyHasPromptedTopic = 'fcm_has_prompted_topic';
  static const String _keyIsSubscribedTopic = 'fcm_is_subscribed_topic';

  static bool get _supportsFcm =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// `true` when the app was opened from a terminated state via a notification tap.
  static bool get launchedFromNotification => _launchedFromNotification;

  /// The target route when launched from a terminated notification.
  static String get initialTargetRoute => _initialTargetRoute;

  /// Helper to determine if a message belongs to the new notification topic.
  static bool _isNotificationTopicMessage(RemoteMessage message) {
    final from = message.from ?? '';
    final dataTopic = message.data['topic']?.toString() ?? '';
    final dataRoute = message.data['route']?.toString() ?? '';
    return from.contains(AppConstants.fcmTopicNotificationTopic) ||
        dataTopic == AppConstants.fcmTopicNotificationTopic ||
        dataRoute == AppRoutes.notifications;
  }

  /// Requests notification permission (iOS/Android) and wires notification tap navigation.
  static Future<void> initialize({
    required GlobalKey<NavigatorState> navigatorKey,
  }) async {
    _navigatorKey = navigatorKey;

    if (!_supportsFcm) return;

    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      if (_isNotificationTopicMessage(message)) {
        _navigateToNotifications(
          title: message.notification?.title,
          body: message.notification?.body,
        );
      } else {
        _navigateToHome();
      }
    });

    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _launchedFromNotification = true;
      if (_isNotificationTopicMessage(initialMessage)) {
        _initialTargetRoute = AppRoutes.notifications;
      } else {
        _initialTargetRoute = AppRoutes.home;
      }
    }
  }

  /// Checks if the user has already been prompted for topic subscription.
  static Future<bool> hasPromptedTopicSubscription() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyHasPromptedTopic) ?? false;
  }

  /// Checks if the user is currently subscribed to the topic in preferences.
  static Future<bool> isSubscribedToTopic() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsSubscribedTopic) ?? false;
  }

  /// Subscribes the user to BOTH FCM topics together at the same time.
  static Future<void> subscribeToTopic() async {
    if (_supportsFcm) {
      try {
        await Future.wait([
          _messaging.subscribeToTopic(AppConstants.fcmTopicNewTopic),
          _messaging.subscribeToTopic(AppConstants.fcmTopicNotificationTopic),
        ]);
        debugPrint(
          '[FCM Subscribed Successfully] Topics: "${AppConstants.fcmTopicNewTopic}" & "${AppConstants.fcmTopicNotificationTopic}"',
        );
      } catch (e) {
        debugPrint('[FCM] Error subscribing to topics: $e');
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHasPromptedTopic, true);
    await prefs.setBool(_keyIsSubscribedTopic, true);
  }

  /// Records that the user declined topic subscription without subscribing.
  static Future<void> declineTopicSubscription() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHasPromptedTopic, true);
    await prefs.setBool(_keyIsSubscribedTopic, false);
  }

  /// Unsubscribes the user from BOTH FCM topics.
  static Future<void> unsubscribeFromTopic() async {
    if (_supportsFcm) {
      try {
        await Future.wait([
          _messaging.unsubscribeFromTopic(AppConstants.fcmTopicNewTopic),
          _messaging.unsubscribeFromTopic(AppConstants.fcmTopicNotificationTopic),
        ]);
      } catch (e) {
        debugPrint('[FCM] Error unsubscribing from topics: $e');
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsSubscribedTopic, false);
  }

  static void _navigateToHome() {
    final navigator = _navigatorKey?.currentState;
    if (navigator == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _navigateToHome());
      return;
    }

    navigator.pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
  }

  static void _navigateToNotifications({String? title, String? body}) {
    final navigator = _navigatorKey?.currentState;
    if (navigator == null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _navigateToNotifications(title: title, body: body),
      );
      return;
    }

    navigator.pushNamed(
      AppRoutes.notifications,
      arguments: {
        'title': title,
        'body': body,
      },
    );
  }
}
