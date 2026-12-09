import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/maps_api_config.dart';
import '../../core/utils/places_logger.dart';
import '../../core/utils/spatial_grid.dart';
import '../models/nearby_place_model.dart';

class NearbyPlacesService {
  NearbyPlacesService({http.Client? client, PlacesLogger? logger})
      : _client = client ?? http.Client(),
        _logger = logger ?? PlacesLogger();

  final http.Client _client;
  final PlacesLogger _logger;

  static const _defaultRadiusMeters = 8047; // 5 miles
  static const _apiTimeout = Duration(seconds: 6);
  static const _diskKeyPrefix = 'places_v2_cache_';

  static const _ttlMasjid = Duration(days: 7);
  static const _ttlHalal = Duration(days: 3);

  static const _overpassEndpoints = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
  ];

  final Map<String, _CacheEntry> _memoryCache = {};
  final Map<String, Future<List<NearbyPlace>>> _inFlight = {};

  Duration _ttlFor(NearbyPlaceType type) =>
      type == NearbyPlaceType.masjid ? _ttlMasjid : _ttlHalal;

  String _gridKey(double lat, double lng, int radius, NearbyPlaceType type) {
    final bucket = SpatialGrid.bucketKey(lat, lng);
    return '${type.name}_${bucket}_$radius';
  }

  Future<List<NearbyPlace>> fetchNearby({
    required double latitude,
    required double longitude,
    required NearbyPlaceType type,
    int radiusMeters = _defaultRadiusMeters,
  }) async {
    if (!_isValidCoordinate(latitude, longitude)) {
      throw ArgumentError('Invalid coordinates for nearby search');
    }

    _logger.logSearchStart(
      type: type,
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
    );

    final key = _gridKey(latitude, longitude, radiusMeters, type);

    final existing = _inFlight[key];
    if (existing != null) {
      _logger.logTier(type, 'In-flight request');
      try {
        final places = await existing;
        final attached = _attachDistances(places, latitude, longitude);
        _logger.logResults(type, attached);
        return attached;
      } catch (e) {
        _logger.logError(type, e);
        rethrow;
      }
    }

    final future = _fetchNearbyPipeline(
      key: key,
      latitude: latitude,
      longitude: longitude,
      type: type,
      radiusMeters: radiusMeters,
    );
    _inFlight[key] = future;
    try {
      final places = await future;
      final attached = _attachDistances(places, latitude, longitude);
      _logger.logResults(type, attached);
      return attached;
    } catch (e) {
      _logger.logError(type, e);
      rethrow;
    } finally {
      _inFlight.remove(key);
    }
  }

  static const hardcodedMasjidOmarMuhammad = NearbyPlace(
    id: 'hardcoded_masjid_omar_muhammad',
    name: 'Masjid Omar Muhammad',
    latitude: 34.286640,
    longitude: -118.8806636,
    distanceMeters: 0,
    type: NearbyPlaceType.masjid,
    address: '702 Walnut St, Moorpark, CA 93021, USA',
    subtitle: 'Jumu\'ah Iqama: 1:40 PM • (805) 304-5940',
    tags: {
      'website': 'masjidomarmoorpark.com',
      'phone': '(805) 304-5940',
      'directions_url': 'https://maps.app.goo.gl/ydYo5XzVdqWc31qw5',
    },
    source: NearbyPlaceSource.cache,
  );

  List<NearbyPlace> _ensureOmarMasjid(
    List<NearbyPlace> places,
    NearbyPlaceType type, {
    required double userLat,
    required double userLng,
    int radiusMeters = _defaultRadiusMeters,
  }) {
    if (type != NearbyPlaceType.masjid) return places;
    final distanceToOmar = Geolocator.distanceBetween(
      userLat,
      userLng,
      hardcodedMasjidOmarMuhammad.latitude,
      hardcodedMasjidOmarMuhammad.longitude,
    );

    // If active location is outside 5 miles (radiusMeters), remove hardcoded mosque if present
    if (distanceToOmar > radiusMeters) {
      return places.where((p) => p.id != hardcodedMasjidOmarMuhammad.id).toList();
    }

    // Within 5 miles: ensure hardcoded mosque is included
    final exists = places.any(
      (p) => p.id == hardcodedMasjidOmarMuhammad.id || p.name.toLowerCase().contains('omar muhammad'),
    );
    if (exists) return places;
    return [hardcodedMasjidOmarMuhammad, ...places];
  }

  Future<List<NearbyPlace>> _fetchNearbyPipeline({
    required String key,
    required double latitude,
    required double longitude,
    required NearbyPlaceType type,
    required int radiusMeters,
  }) async {
    final ttl = _ttlFor(type);

    final memory = _memoryCache[key];
    if (memory != null && !memory.isExpired(ttl)) {
      _logger.logTier(type, 'Memory Cache', count: memory.places.length);
      return _ensureOmarMasjid(
        _tagSource(memory.places, NearbyPlaceSource.cache),
        type,
        userLat: latitude,
        userLng: longitude,
        radiusMeters: radiusMeters,
      );
    }

    final disk = await _readDiskCache(key);
    if (disk != null && !disk.isExpired(ttl)) {
      _memoryCache[key] = disk;
      _logger.logTier(type, 'Disk Cache', count: disk.places.length);
      return _ensureOmarMasjid(
        _tagSource(disk.places, NearbyPlaceSource.cache),
        type,
        userLat: latitude,
        userLng: longitude,
        radiusMeters: radiusMeters,
      );
    }

    final stale = disk ?? (memory != null && memory.isExpired(ttl) ? memory : null);

    List<NearbyPlace> places = [];
    NearbyPlaceSource? source;

    final geoPlaces = await _tryGeoapify(
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
      type: type,
    );

    if (geoPlaces != null && _geoapifyAcceptable(geoPlaces, type)) {
      places = geoPlaces;
      source = NearbyPlaceSource.geoapify;
      _logger.logTier(type, 'Geoapify', count: places.length);
    } else {
      if (geoPlaces != null) {
        _logger.logProviderAttempt(
          type,
          'Geoapify',
          status: 'below threshold, trying TomTom',
          count: geoPlaces.length,
        );
      }
      final tomtomPlaces = await _tryTomtom(
        latitude: latitude,
        longitude: longitude,
        radiusMeters: radiusMeters,
        type: type,
      );

      if (tomtomPlaces != null && tomtomPlaces.isNotEmpty) {
        places = tomtomPlaces;
        source = NearbyPlaceSource.tomtom;
        _logger.logTier(type, 'TomTom', count: places.length);
      } else if (geoPlaces != null && geoPlaces.isNotEmpty) {
        places = geoPlaces;
        source = NearbyPlaceSource.geoapify;
        _logger.logTier(type, 'Geoapify (fallback)', count: places.length);
      } else {
        try {
          places = await _queryOverpass(
            latitude: latitude,
            longitude: longitude,
            radiusMeters: radiusMeters,
            type: type,
          );
          if (places.isNotEmpty) {
            source = NearbyPlaceSource.overpass;
            _logger.logTier(type, 'Overpass', count: places.length);
          }
        } catch (e) {
          if (stale != null && stale.places.isNotEmpty) {
            _logger.logTier(
              type,
              'Cache (stale fallback)',
              count: stale.places.length,
            );
            return _ensureOmarMasjid(
              _tagSource(stale.places, NearbyPlaceSource.cache),
              type,
              userLat: latitude,
              userLng: longitude,
              radiusMeters: radiusMeters,
            );
          }
          if (type == NearbyPlaceType.masjid) {
            final distanceToOmar = Geolocator.distanceBetween(
              latitude,
              longitude,
              hardcodedMasjidOmarMuhammad.latitude,
              hardcodedMasjidOmarMuhammad.longitude,
            );
            if (distanceToOmar <= radiusMeters) {
              _logger.logTier(type, 'Hardcoded fallback (Masjid Omar Muhammad)', count: 1);
              return [hardcodedMasjidOmarMuhammad];
            }
          }
          rethrow;
        }
      }
    }

    if (places.isEmpty) {
      if (stale != null && stale.places.isNotEmpty) {
        _logger.logTier(
          type,
          'Cache (stale fallback)',
          count: stale.places.length,
        );
        return _ensureOmarMasjid(
          _tagSource(stale.places, NearbyPlaceSource.cache),
          type,
          userLat: latitude,
          userLng: longitude,
          radiusMeters: radiusMeters,
        );
      }
      if (type == NearbyPlaceType.masjid) {
        final distanceToOmar = Geolocator.distanceBetween(
          latitude,
          longitude,
          hardcodedMasjidOmarMuhammad.latitude,
          hardcodedMasjidOmarMuhammad.longitude,
        );
        if (distanceToOmar <= radiusMeters) {
          _logger.logTier(type, 'Hardcoded fallback (Masjid Omar Muhammad)', count: 1);
          return [hardcodedMasjidOmarMuhammad];
        }
      }
      return [];
    }

    var tagged = _tagSource(places, source!);
    tagged = _ensureOmarMasjid(
      tagged,
      type,
      userLat: latitude,
      userLng: longitude,
      radiusMeters: radiusMeters,
    );

    final entry = _CacheEntry(places: tagged, storedAt: DateTime.now());
    _memoryCache[key] = entry;
    unawaited(_writeDiskCache(key, entry));
    return tagged;
  }

  bool _geoapifyAcceptable(List<NearbyPlace> places, NearbyPlaceType type) {
    if (type == NearbyPlaceType.masjid) return places.isNotEmpty;
    return places.length >= 3;
  }

  List<NearbyPlace> _tagSource(List<NearbyPlace> places, NearbyPlaceSource source) {
    return places
        .map(
          (p) => NearbyPlace(
            id: p.id,
            name: p.name,
            latitude: p.latitude,
            longitude: p.longitude,
            distanceMeters: p.distanceMeters,
            type: p.type,
            address: p.address,
            subtitle: p.subtitle,
            tags: p.tags,
            source: source,
          ),
        )
        .toList();
  }

  Future<List<NearbyPlace>?> _tryGeoapify({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    required NearbyPlaceType type,
  }) async {
    if (!MapsApiConfig.hasGeoapify) {
      _logger.logProviderAttempt(type, 'Geoapify', status: 'skipped (no API key)');
      return null;
    }

    final categories = type == NearbyPlaceType.masjid
        ? 'religion.place_of_worship.islam'
        : 'catering.restaurant.halal,catering.fast_food.halal,catering.cafe.halal,catering.takeaway.halal';

    final params = <String, String>{
      'categories': categories,
      'filter': 'circle:$longitude,$latitude,$radiusMeters',
      'bias': 'proximity:$longitude,$latitude',
      'limit': '25',
      'apiKey': MapsApiConfig.geoapifyApiKey,
    };

    if (type == NearbyPlaceType.halalFood) {
      params['conditions'] = 'diet.halal';
    }

    final uri = Uri.https('api.geoapify.com', '/v2/places', params);

    try {
      final response = await _client.get(uri).timeout(_apiTimeout);
      _logger.logApiResponse(
        type,
        'Geoapify',
        url: uri.toString(),
        statusCode: response.statusCode,
        responseBody: response.body,
      );
      if (_isRetryableHttp(response.statusCode) || response.statusCode != 200) {
        _logger.logProviderAttempt(
          type,
          'Geoapify',
          status: 'HTTP ${response.statusCode}',
        );
        return null;
      }

      final parsed = _parseGeoapifyJson(response.body, type);
      _logger.logProviderAttempt(type, 'Geoapify', status: 'ok', count: parsed.length);
      return parsed;
    } catch (e) {
      _logger.logProviderAttempt(type, 'Geoapify', status: 'error', detail: '$e');
      return null;
    }
  }

  List<NearbyPlace> _parseGeoapifyJson(String body, NearbyPlaceType type) {
    final decoded = json.decode(body) as Map<String, dynamic>;
    final features = decoded['features'] as List<dynamic>? ?? [];
    final places = <NearbyPlace>[];

    for (final raw in features) {
      if (raw is! Map<String, dynamic>) continue;
      final props = raw['properties'] as Map<String, dynamic>? ?? {};
      final geometry = raw['geometry'] as Map<String, dynamic>?;
      final coords = geometry?['coordinates'] as List<dynamic>?;
      if (coords == null || coords.length < 2) continue;

      final lon = (coords[0] as num).toDouble();
      final lat = (coords[1] as num).toDouble();
      final name = (props['name'] as String?)?.trim();
      if (name == null || name.isEmpty) continue;

      final address = props['formatted'] as String? ?? props['address_line1'] as String?;
      final placeId = props['place_id']?.toString() ?? 'geoapify_${lat}_$lon';

      String? subtitle;
      final rawCategories = props['properties']?['categories'] ?? props['categories'];
      if (rawCategories is List) {
        final filtered = rawCategories
            .whereType<String>()
            .where((c) => !c.startsWith('building'))
            .toList();
        subtitle = filtered.isNotEmpty
            ? filtered.join(', ')
            : rawCategories.map((e) => e.toString()).join(', ');
      } else if (rawCategories != null) {
        subtitle = rawCategories.toString();
      }

      places.add(
        NearbyPlace(
          id: placeId,
          name: name,
          latitude: lat,
          longitude: lon,
          distanceMeters: 0,
          type: type,
          address: address,
          subtitle: subtitle,
        ),
      );
    }
    return places;
  }

  Future<List<NearbyPlace>?> _tryTomtom({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    required NearbyPlaceType type,
  }) async {
    if (!MapsApiConfig.hasTomtom) {
      _logger.logProviderAttempt(type, 'TomTom', status: 'skipped (no API key)');
      return null;
    }

    final query = type == NearbyPlaceType.masjid ? 'mosque OR masjid' : 'halal food';
    final encodedQuery = Uri.encodeComponent(query);

    final params = <String, String>{
      'lat': latitude.toString(),
      'lon': longitude.toString(),
      'radius': radiusMeters.toString(),
      'limit': '25',
      'key': MapsApiConfig.tomtomApiKey,
    };
    if (type == NearbyPlaceType.masjid) {
      params['categorySet'] = '7339';
    }

    final uri = Uri.https('api.tomtom.com', '/search/2/search/$encodedQuery.json', params);

    try {
      final response = await _client.get(uri).timeout(_apiTimeout);
      _logger.logApiResponse(
        type,
        'TomTom',
        url: uri.toString(),
        statusCode: response.statusCode,
        responseBody: response.body,
      );
      if (_isRetryableHttp(response.statusCode) || response.statusCode != 200) {
        _logger.logProviderAttempt(
          type,
          'TomTom',
          status: 'HTTP ${response.statusCode}',
        );
        return null;
      }

      final parsed = _parseTomtomJson(response.body, type);
      _logger.logProviderAttempt(type, 'TomTom', status: 'ok', count: parsed.length);
      return parsed;
    } catch (e) {
      _logger.logProviderAttempt(type, 'TomTom', status: 'error', detail: '$e');
      return null;
    }
  }

  List<NearbyPlace> _parseTomtomJson(String body, NearbyPlaceType type) {
    final decoded = json.decode(body) as Map<String, dynamic>;
    final results = decoded['results'] as List<dynamic>? ?? [];
    final places = <NearbyPlace>[];

    for (final raw in results) {
      if (raw is! Map<String, dynamic>) continue;
      final position = raw['position'] as Map<String, dynamic>?;
      if (position == null) continue;
      final lat = (position['lat'] as num?)?.toDouble();
      final lon = (position['lon'] as num?)?.toDouble();
      if (lat == null || lon == null) continue;

      final poi = raw['poi'] as Map<String, dynamic>?;
      final name = (poi?['name'] as String?)?.trim() ??
          (raw['address'] as Map<String, dynamic>?)?['freeformAddress'] as String?;
      if (name == null || name.isEmpty) continue;

      final addressMap = raw['address'] as Map<String, dynamic>?;
      final address = addressMap?['freeformAddress'] as String?;
      final id = raw['id']?.toString() ?? 'tomtom_${lat}_$lon';

      places.add(
        NearbyPlace(
          id: id,
          name: name,
          latitude: lat,
          longitude: lon,
          distanceMeters: 0,
          type: type,
          address: address,
          subtitle: poi?['classifications']?.toString(),
        ),
      );
    }
    return places;
  }

  static bool _isRetryableHttp(int statusCode) {
    return statusCode == 401 ||
        statusCode == 403 ||
        statusCode == 429 ||
        statusCode >= 500;
  }

  static bool _isValidCoordinate(double lat, double lng) {
    return lat.abs() > 1e-6 &&
        lng.abs() > 1e-6 &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180;
  }

  List<NearbyPlace> _attachDistances(
    List<NearbyPlace> places,
    double userLat,
    double userLng,
  ) {
    return places
        .map((p) {
          final distance = Geolocator.distanceBetween(userLat, userLng, p.latitude, p.longitude);
          return NearbyPlace(
            id: p.id,
            name: p.name,
            latitude: p.latitude,
            longitude: p.longitude,
            distanceMeters: distance,
            type: p.type,
            address: p.address,
            subtitle: p.subtitle,
            tags: p.tags,
            source: p.source,
          );
        })
        .toList()
      ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
  }

  Future<List<NearbyPlace>> _queryOverpass({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    required NearbyPlaceType type,
  }) async {
    final query = _buildQuery(latitude, longitude, radiusMeters, type);

    Object? lastError;
    for (final endpoint in _overpassEndpoints) {
      try {
        final response = await _client
            .post(
              Uri.parse(endpoint),
              headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
              body: 'data=${Uri.encodeComponent(query)}',
            )
            .timeout(const Duration(seconds: 25));

        _logger.logApiResponse(
          type,
          'Overpass',
          url: endpoint,
          statusCode: response.statusCode,
          responseBody: response.body,
        );

        if (response.statusCode == 429 || response.statusCode == 504) {
          lastError = Exception('Overpass ${response.statusCode}');
          _logger.logProviderAttempt(
            type,
            'Overpass',
            status: 'HTTP ${response.statusCode}',
            detail: endpoint,
          );
          continue;
        }
        if (response.statusCode != 200) {
          lastError = Exception('Overpass error ${response.statusCode}');
          _logger.logProviderAttempt(
            type,
            'Overpass',
            status: 'HTTP ${response.statusCode}',
            detail: endpoint,
          );
          continue;
        }

        final parsed = _parseOverpassJson(response.body, type);
        _logger.logProviderAttempt(
          type,
          'Overpass',
          status: 'ok',
          count: parsed.length,
          detail: endpoint,
        );
        return parsed;
      } catch (e) {
        lastError = e;
        _logger.logProviderAttempt(
          type,
          'Overpass',
          status: 'error',
          detail: '$endpoint: $e',
        );
      }
    }
    throw lastError ?? Exception('Overpass request failed');
  }

  String _buildQuery(double lat, double lng, int radius, NearbyPlaceType type) {
    if (type == NearbyPlaceType.masjid) {
      return '''
[out:json][timeout:25];
(
  nwr["amenity"="place_of_worship"]["religion"="muslim"](around:$radius,$lat,$lng);
  nwr["building"="mosque"](around:$radius,$lat,$lng);
  nwr["amenity"="islamic_centre"](around:$radius,$lat,$lng);
);
out center body;
''';
    }
    return '''
[out:json][timeout:25];
(
  nwr["amenity"~"^(restaurant|fast_food|cafe|food_court)\$"]["diet:halal"~"^(yes|only)\$",i](around:$radius,$lat,$lng);
  nwr["amenity"~"^(restaurant|fast_food|cafe|food_court)\$"]["halal"~"^(yes|only)\$",i](around:$radius,$lat,$lng);
  nwr["amenity"~"^(restaurant|fast_food|cafe|food_court)\$"]["cuisine"~"halal",i](around:$radius,$lat,$lng);
);
out center body;
''';
  }

  List<NearbyPlace> _parseOverpassJson(String body, NearbyPlaceType type) {
    final decoded = json.decode(body) as Map<String, dynamic>;
    final elements = decoded['elements'] as List<dynamic>? ?? [];

    final places = <NearbyPlace>[];
    for (final raw in elements) {
      if (raw is! Map<String, dynamic>) continue;
      final el = raw;

      final tags = (el['tags'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())) ??
          <String, String>{};

      final elementType = _classify(tags);
      if (elementType == null || elementType != type) continue;

      final coords = _readCoordinates(el);
      if (coords == null) continue;
      final lat = coords.$1;
      final lng = coords.$2;

      final addressParts = [
        tags['addr:street'],
        tags['addr:city'],
        tags['addr:postcode'],
      ].whereType<String>().where((s) => s.isNotEmpty).toList();

      final name = _displayName(tags, elementType, addressParts);

      String? subtitle;
      if (elementType == NearbyPlaceType.masjid) {
        subtitle = tags['denomination'] ?? tags['religion'];
      } else {
        subtitle = tags['cuisine'] ?? tags['diet:halal'] ?? tags['halal'];
      }

      places.add(
        NearbyPlace(
          id: '${el['type']}_${el['id']}',
          name: name,
          latitude: lat,
          longitude: lng,
          distanceMeters: 0,
          type: elementType,
          address: addressParts.isEmpty ? null : addressParts.join(', '),
          subtitle: subtitle,
          tags: tags,
        ),
      );
    }
    return places;
  }

  NearbyPlaceType? _classify(Map<String, String> tags) {
    final religion = tags['religion']?.toLowerCase();
    final amenity = tags['amenity']?.toLowerCase();
    final building = tags['building']?.toLowerCase();

    final isMasjid = (amenity == 'place_of_worship' && religion == 'muslim') ||
        building == 'mosque' ||
        amenity == 'islamic_centre';
    if (isMasjid) return NearbyPlaceType.masjid;

    final diet = tags['diet:halal']?.toLowerCase();
    final halal = tags['halal']?.toLowerCase();
    final cuisine = tags['cuisine']?.toLowerCase() ?? '';

    final isFoodAmenity = amenity == 'restaurant' ||
        amenity == 'fast_food' ||
        amenity == 'cafe' ||
        amenity == 'food_court';

    final isHalal = diet == 'yes' ||
        diet == 'only' ||
        halal == 'yes' ||
        halal == 'only' ||
        cuisine.contains('halal');

    if (isHalal && (isFoodAmenity || cuisine.isNotEmpty)) return NearbyPlaceType.halalFood;
    return null;
  }

  (double, double)? _readCoordinates(Map<String, dynamic> el) {
    final directLat = el['lat'];
    final directLon = el['lon'];
    if (directLat is num && directLon is num) {
      return (directLat.toDouble(), directLon.toDouble());
    }

    final center = el['center'];
    if (center is Map) {
      final cLat = center['lat'];
      final cLon = center['lon'];
      if (cLat is num && cLon is num) {
        return (cLat.toDouble(), cLon.toDouble());
      }
    }
    return null;
  }

  String _displayName(
    Map<String, String> tags,
    NearbyPlaceType type,
    List<String> addressParts,
  ) {
    final explicit = tags['name'];
    if (explicit != null && explicit.trim().isNotEmpty) {
      return explicit.trim();
    }

    final street = tags['addr:street'];
    if (type == NearbyPlaceType.masjid) {
      if (street != null && street.isNotEmpty) return 'Masjid — $street';
      return 'Masjid';
    }

    if (street != null && street.isNotEmpty) return 'Halal Restaurant — $street';
    if (tags['amenity'] == 'restaurant' || tags['amenity'] == 'fast_food') {
      return 'Halal Restaurant';
    }
    return 'Halal Restaurant';
  }

  Future<_CacheEntry?> _readDiskCache(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_diskKeyPrefix$key') ?? prefs.getString('overpass_cache_$key');
    if (raw == null) return null;
    try {
      final map = json.decode(raw) as Map<String, dynamic>;
      final storedAt = DateTime.parse(map['storedAt'] as String);
      final placesJson = map['places'] as List<dynamic>;
      final places = placesJson.map((p) {
        final m = p as Map<String, dynamic>;
        NearbyPlaceSource? source;
        final sourceRaw = m['source'] as String?;
        if (sourceRaw != null) {
          try {
            source = NearbyPlaceSource.values.byName(sourceRaw);
          } catch (_) {}
        }
        return NearbyPlace(
          id: m['id'] as String,
          name: m['name'] as String,
          latitude: (m['latitude'] as num).toDouble(),
          longitude: (m['longitude'] as num).toDouble(),
          distanceMeters: (m['distanceMeters'] as num).toDouble(),
          type: NearbyPlaceType.values.byName(m['type'] as String),
          address: m['address'] as String?,
          subtitle: m['subtitle'] as String?,
          source: source,
        );
      }).toList();
      return _CacheEntry(places: places, storedAt: storedAt);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeDiskCache(String key, _CacheEntry entry) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = json.encode({
      'storedAt': entry.storedAt.toIso8601String(),
      'places': entry.places
          .map(
            (p) => {
              'id': p.id,
              'name': p.name,
              'latitude': p.latitude,
              'longitude': p.longitude,
              'distanceMeters': p.distanceMeters,
              'type': p.type.name,
              'address': p.address,
              'subtitle': p.subtitle,
              if (p.source != null) 'source': p.source!.name,
            },
          )
          .toList(),
    });
    await prefs.setString('$_diskKeyPrefix$key', payload);
  }
}

class _CacheEntry {
  _CacheEntry({required this.places, required this.storedAt});

  final List<NearbyPlace> places;
  final DateTime storedAt;

  bool isExpired(Duration ttl) => DateTime.now().difference(storedAt) > ttl;
}