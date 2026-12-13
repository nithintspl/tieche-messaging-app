import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tieche_messaging_app/core/config/maps_api_config.dart';
import 'package:tieche_messaging_app/core/utils/places_logger.dart';
import 'package:tieche_messaging_app/data/models/nearby_place_model.dart';
import 'package:tieche_messaging_app/data/services/nearby_places_service.dart';

void main() {
  setUp(() {
    MapsApiConfig.overrideGeoapifyApiKey = 'test_geoapify_key';
    MapsApiConfig.overrideTomtomApiKey = 'test_tomtom_key';
  });

  tearDown(() {
    MapsApiConfig.overrideGeoapifyApiKey = null;
    MapsApiConfig.overrideTomtomApiKey = null;
  });

  group('PlacesLogger', () {
    test('logs masjid and halal food results to sink', () {
      final logs = <String>[];
      final logger = PlacesLogger(sink: logs.add);

      logger.logSearchStart(
        type: NearbyPlaceType.masjid,
        latitude: 34.2818,
        longitude: -118.8741,
        radiusMeters: 8047,
      );
      logger.logTier(NearbyPlaceType.masjid, 'Geoapify', count: 1);
      logger.logResults(NearbyPlaceType.masjid, const [
        NearbyPlace(
          id: 'm1',
          name: 'Masjid Omar',
          latitude: 34.2818,
          longitude: -118.8741,
          distanceMeters: 250,
          type: NearbyPlaceType.masjid,
          address: '123 Main St',
          source: NearbyPlaceSource.geoapify,
        ),
      ]);

      logger.logResults(NearbyPlaceType.halalFood, const []);

      expect(logs, hasLength(6));
      expect(logs[0], contains('[PlacesLogger][Masjid] Search started'));
      expect(logs[1], contains('[PlacesLogger][Masjid] Served from: Geoapify (1 results)'));
      expect(logs[2], contains('[PlacesLogger][Masjid] Results (1):'));
      expect(logs[3], contains('#1 Masjid Omar'));
      expect(logs[4], contains('[PlacesLogger][HalalFood] Results (0):'));
      expect(logs[5], contains('(no results found)'));
    });

    test('formats non-empty results with distance, source, and metadata', () {
      final logs = <String>[];
      final logger = PlacesLogger(sink: logs.add);

      logger.logResults(NearbyPlaceType.halalFood, const [
        NearbyPlace(
          id: 'f1',
          name: 'Crescent Grill',
          latitude: 34.2820,
          longitude: -118.8750,
          distanceMeters: 805,
          type: NearbyPlaceType.halalFood,
          address: '456 Oak Ave',
          subtitle: 'Mediterranean',
          source: NearbyPlaceSource.tomtom,
        ),
      ]);

      expect(logs, hasLength(2));
      expect(logs[0], '[PlacesLogger][HalalFood] Results (1):');
      expect(logs[1], contains('#1 Crescent Grill'));
      expect(logs[1], contains('0.5 miles (805m)'));
      expect(logs[1], contains('source=tomtom'));
      expect(logs[1], contains('addr=456 Oak Ave'));
      expect(logs[1], contains('info=Mediterranean'));
    });

    test('does not emit logs when disabled', () {
      final logs = <String>[];
      final logger = PlacesLogger(sink: logs.add, enabled: false);

      logger.logSearchStart(
        type: NearbyPlaceType.masjid,
        latitude: 34.2818,
        longitude: -118.8741,
        radiusMeters: 8047,
      );
      logger.logResults(NearbyPlaceType.masjid, const []);
      logger.logError(NearbyPlaceType.masjid, Exception('boom'));

      expect(logs, isEmpty);
    });
  });

  group('NearbyPlacesService logging integration', () {
    test('logs search lifecycle and parsed food results from provider', () async {
      SharedPreferences.setMockInitialValues({});
      final logs = <String>[];
      final logger = PlacesLogger(sink: logs.add);

      final client = MockClient((request) async {
        if (request.url.host == 'api.geoapify.com') {
          return http.Response(
            json.encode({
              'features': [
                {
                  'properties': {
                    'place_id': 'g1',
                    'name': 'Halal Spot 1',
                    'formatted': '100 First St',
                  },
                  'geometry': {
                    'coordinates': [-118.8741, 34.2818],
                  },
                },
                {
                  'properties': {
                    'place_id': 'g2',
                    'name': 'Halal Spot 2',
                    'formatted': '200 Second St',
                  },
                  'geometry': {
                    'coordinates': [-118.8750, 34.2825],
                  },
                },
                {
                  'properties': {
                    'place_id': 'g3',
                    'name': 'Halal Spot 3',
                    'formatted': '300 Third St',
                  },
                  'geometry': {
                    'coordinates': [-118.8760, 34.2830],
                  },
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final service = NearbyPlacesService(client: client, logger: logger);
      final results = await service.fetchNearby(
        latitude: 34.2818,
        longitude: -118.8741,
        type: NearbyPlaceType.halalFood,
      );

      expect(results, hasLength(3));
      expect(logs.any((l) => l.contains('[PlacesLogger][HalalFood] Search started')), isTrue);
      expect(logs.any((l) => l.contains('Provider Geoapify: ok (3 results)')), isTrue);
      expect(logs.any((l) => l.contains('Served from: Geoapify (3 results)')), isTrue);
      expect(logs.any((l) => l.contains('Halal Spot 1')), isTrue);
      expect(logs.any((l) => l.contains('Halal Spot 2')), isTrue);
      expect(logs.any((l) => l.contains('Halal Spot 3')), isTrue);
    });
  });
}
