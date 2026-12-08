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

  static const String _keyHasPromptedTopic = 'fcm_has_prompted_topic';
  static const String _keyIsSubscribedTopic = 'fcm_is_subscribed_topic';

  static bool get _supportsFcm =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// `true` when the app was opened from a terminated state via a notification tap.
  static bool get launchedFromNotification => _launchedFromNotification;

  /// Requests notification permission (iOS) and wires tap → home navigation.
  /// Does NOT automatically subscribe to the topic; user must opt-in via prompt.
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

    FirebaseMessaging.onMessageOpenedApp.listen((_) {
      _navigateToHome();
    });

    final initialMessage = await _messaging.getInitialMessage();
    _launchedFromNotification = initialMessage != null;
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

  /// Subscribes the user to the FCM topic and records their choice.
  static Future<void> subscribeToTopic() async {
    if (_supportsFcm) {
      try {
        await _messaging.subscribeToTopic(AppConstants.fcmTopicNewTopic);
      } catch (e) {
        debugPrint('[FCM] Error subscribing to topic: $e');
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

  /// Unsubscribes the user from the FCM topic and updates preferences.
  static Future<void> unsubscribeFromTopic() async {
    if (_supportsFcm) {
      try {
        await _messaging.unsubscribeFromTopic(AppConstants.fcmTopicNewTopic);
      } catch (e) {
        debugPrint('[FCM] Error unsubscribing from topic: $e');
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
}
