import 'package:flutter_test/flutter_test.dart';
import 'package:tieche_messaging_app/data/models/nearby_place_model.dart';

void main() {
  NearbyPlace makePlace(double distanceMeters) {
    return NearbyPlace(
      id: 'test',
      name: 'Test Place',
      latitude: 34.2818,
      longitude: -118.8741,
      distanceMeters: distanceMeters,
      type: NearbyPlaceType.masjid,
    );
  }

  group('NearbyPlace.distanceLabel', () {
    test('formats distances under 0.1 miles in feet', () {
      expect(makePlace(0).distanceLabel, '0 ft');
      expect(makePlace(50).distanceLabel, '164 ft');
      expect(makePlace(160).distanceLabel, '525 ft');
    });

    test('formats distances of 0.1 miles and above in miles', () {
      expect(makePlace(161).distanceLabel, '0.1 miles');
      expect(makePlace(804.672).distanceLabel, '0.5 miles');
      expect(makePlace(1609.344).distanceLabel, '1.0 miles');
      expect(makePlace(5000).distanceLabel, '3.1 miles');
      expect(makePlace(8047).distanceLabel, '5.0 miles');
    });
  });
}
