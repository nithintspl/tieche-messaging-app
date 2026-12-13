import 'package:flutter/foundation.dart';

/// Map / geocoding API keys — pass at build/run time via --dart-define or environment variables.
///
/// Example:
/// `flutter run --dart-define=GEOAPIFY_API_KEY=... --dart-define=TOMTOM_API_KEY=...`
class MapsApiConfig {
  MapsApiConfig._();

  static String? _overrideGeoapifyApiKey;
  static String? _overrideTomtomApiKey;

  @visibleForTesting
  static set overrideGeoapifyApiKey(String? value) => _overrideGeoapifyApiKey = value;

  @visibleForTesting
  static set overrideTomtomApiKey(String? value) => _overrideTomtomApiKey = value;

  static const String _geoapifyApiKeyEnv = String.fromEnvironment(
    'GEOAPIFY_API_KEY',
    defaultValue: 'e0a77673e3b144f1be9c94a9fe2d264e',
  );

  static const String _tomtomApiKeyEnv = String.fromEnvironment(
    'TOMTOM_API_KEY',
    defaultValue: 'esUAEEEuOstCHl8Z7LUOrz3braPzywdN',
  );

  static String get geoapifyApiKey => _overrideGeoapifyApiKey ?? _geoapifyApiKeyEnv;

  static String get tomtomApiKey => _overrideTomtomApiKey ?? _tomtomApiKeyEnv;

  static bool get hasGeoapify => geoapifyApiKey.trim().isNotEmpty;

  static bool get hasTomtom => tomtomApiKey.trim().isNotEmpty;
}