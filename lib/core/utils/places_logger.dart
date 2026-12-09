import 'package:flutter/foundation.dart';

import '../../data/models/nearby_place_model.dart';

/// Logs search lifecycle, provider fallback tiers, and results for nearby
/// places (Masjids) and Halal food searches to the debug console.
class PlacesLogger {
  PlacesLogger({
    void Function(String message)? sink,
    this.enabled = true,
  }) : _sink = sink ?? debugPrint;

  final void Function(String message) _sink;
  final bool enabled;

  static String _typeLabel(NearbyPlaceType type) {
    return switch (type) {
      NearbyPlaceType.masjid => 'Masjid',
      NearbyPlaceType.halalFood => 'HalalFood',
    };
  }

  void _log(NearbyPlaceType type, String message) {
    if (!enabled) return;
    _sink('[PlacesLogger][${_typeLabel(type)}] $message');
  }

  /// Logs the start of a nearby places or Halal food search.
  void logSearchStart({
    required NearbyPlaceType type,
    required double latitude,
    required double longitude,
    required int radiusMeters,
  }) {
    _log(
      type,
      'Search started | lat=${latitude.toStringAsFixed(5)}, '
      'lng=${longitude.toStringAsFixed(5)}, radius=${radiusMeters}m',
    );
  }

  /// Logs which cache or API tier served the search results.
  void logTier(NearbyPlaceType type, String tier, {int? count}) {
    final suffix = count != null ? ' ($count results)' : '';
    _log(type, 'Served from: $tier$suffix');
  }

  /// Logs an individual provider attempt (skipped, HTTP failure, or result count).
  void logProviderAttempt(
    NearbyPlaceType type,
    String provider, {
    required String status,
    int? count,
    String? detail,
  }) {
    final countPart = count != null ? ' ($count results)' : '';
    final detailPart = detail != null ? ' — $detail' : '';
    _log(type, 'Provider $provider: $status$countPart$detailPart');
  }

  /// Logs full HTTP response payload from an API provider.
  void logApiResponse(
    NearbyPlaceType type,
    String provider, {
    required String url,
    required int statusCode,
    required String responseBody,
  }) {
    if (!enabled) return;
    final snippet = responseBody.length > 1000
        ? '${responseBody.substring(0, 1000)}... [truncated ${responseBody.length} bytes]'
        : responseBody;
    _log(type, 'API Response [$provider] HTTP $statusCode | URL: $url\n  Payload: $snippet');
  }

  /// Logs the final sorted search results to the console.
  void logResults(NearbyPlaceType type, List<NearbyPlace> places) {
    _log(type, 'Results (${places.length}):');
    if (places.isEmpty) {
      _log(type, '  (no results found)');
      return;
    }

    for (var i = 0; i < places.length; i++) {
      final place = places[i];
      final source = place.source?.name ?? 'unknown';
      final coords =
          '${place.latitude.toStringAsFixed(5)},${place.longitude.toStringAsFixed(5)}';
      final parts = <String>[
        '  #${i + 1} ${place.name}',
        '${place.distanceLabel} (${place.distanceMeters.round()}m)',
        'source=$source',
        'coords=($coords)',
        if (place.address != null && place.address!.isNotEmpty)
          'addr=${place.address}',
        if (place.subtitle != null && place.subtitle!.isNotEmpty)
          'info=${place.subtitle}',
      ];
      _log(type, parts.join(' | '));
    }
  }

  /// Logs an error encountered while searching.
  void logError(NearbyPlaceType type, Object error) {
    _log(type, 'Search failed: $error');
  }
}
