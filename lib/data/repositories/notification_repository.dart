import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../core/constants/app_constants.dart';
import '../models/notification_model.dart';

abstract class NotificationRepository {
  Future<List<AppNotification>> getNotifications();
}

class HttpNotificationRepository implements NotificationRepository {
  final http.Client _client;

  HttpNotificationRepository({http.Client? client}) : _client = client ?? http.Client();

  Future<http.Response> _getWithHostFallback(String endpoint) async {
    final attemptedUrls = <Uri>[];
    Object? lastError;

    for (final baseUrl in AppConstants.apiBaseUrls) {
      final url = Uri.parse('$baseUrl$endpoint');
      attemptedUrls.add(url);
      try {
        final response = await _client.get(url).timeout(const Duration(seconds: 12));
        debugPrint('[NotificationRepository] GET $url | HTTP ${response.statusCode}');
        if (response.statusCode == 200) {
          return response;
        }
      } catch (e) {
        lastError = e;
      }
    }

    throw Exception(
      'Network error: Failed to connect. Attempted: ${attemptedUrls.join(', ')}'
      '${lastError != null ? ' - $lastError' : ''}',
    );
  }

  @override
  Future<List<AppNotification>> getNotifications() async {
    try {
      final response = await _getWithHostFallback('/api/notifications');

      if (response.statusCode == 200) {
        final dynamic decoded = json.decode(response.body);

        List<dynamic> listData;
        if (decoded is List) {
          if (decoded.isNotEmpty && decoded.first is List) {
            listData = decoded.first as List<dynamic>;
          } else {
            listData = decoded;
          }
        } else {
          throw Exception('Invalid response format: expected a JSON list');
        }

        return listData
            .map((jsonItem) => AppNotification.fromJson(jsonItem as Map<String, dynamic>))
            .toList();
      } else {
        throw Exception('Failed to load notifications (Status Code: ${response.statusCode})');
      }
    } catch (e) {
      throw Exception(e.toString());
    }
  }
}
