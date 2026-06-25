import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:factory_attendance/core/utils/gps_validator.dart';

void main() {
  group('GPSValidator Unit Tests', () {
    late GPSValidator gpsValidator;

    setUp(() {
      gpsValidator = GPSValidator();
    });

    // Helper to create a Position instance mock
    Position createPosition({
      required double latitude,
      required double longitude,
    }) {
      return Position(
        latitude: latitude,
        longitude: longitude,
        timestamp: DateTime.now(),
        accuracy: 1.0,
        altitude: 0.0,
        heading: 0.0,
        speed: 0.0,
        speedAccuracy: 0.0,
        altitudeAccuracy: 0.0,
        headingAccuracy: 0.0,
      );
    }

    group('Haversine Formula Distance Calculation', () {
      test('should return 0 meters for the exact same coordinate', () {
        final distance = GPSValidator.haversineDistance(
          lat1: GPSValidator.officeLatitude,
          lon1: GPSValidator.officeLongitude,
          lat2: GPSValidator.officeLatitude,
          lon2: GPSValidator.officeLongitude,
        );
        expect(distance, 0.0);
      });

      test('should calculate correct distance for a known close point', () {
        // Office center is -6.973224609496422, 107.63048110184536
        // Let's test a point slightly offset: -6.9740, 107.6310
        final distance = GPSValidator.haversineDistance(
          lat1: GPSValidator.officeLatitude,
          lon1: GPSValidator.officeLongitude,
          lat2: -6.9740,
          lon2: 107.6310,
        );
        
        // Assert distance is within realistic limits
        expect(distance, greaterThan(50));
        expect(distance, lessThan(200));
      });
    });

    group('User Location Validation', () {
      test('should return IN_AREA when user is within 500 meters of the office', () async {
        // Position inside factory radius
        final positionInside = createPosition(
          latitude: GPSValidator.officeLatitude,
          longitude: GPSValidator.officeLongitude,
        );

        final resultEither = await gpsValidator.validateUserLocation(
          positionOverride: () async => positionInside,
        );

        expect(resultEither.isRight(), isTrue);
        resultEither.fold(
          (failure) => fail('Should not return failure'),
          (result) {
            expect(result.statusTag, 'IN_AREA');
            expect(result.isInArea, isTrue);
            expect(result.distanceMeters, lessThan(GPSValidator.maxRadiusMeters));
          },
        );
      });

      test('should return OUTSIDE_AREA when user is beyond 500 meters of the office', () async {
        // A point far away
        final positionOutside = createPosition(latitude: -6.1754, longitude: 106.8272);

        final resultEither = await gpsValidator.validateUserLocation(
          positionOverride: () async => positionOutside,
        );

        expect(resultEither.isRight(), isTrue);
        resultEither.fold(
          (failure) => fail('Should not return failure'),
          (result) {
            expect(result.statusTag, 'OUTSIDE_AREA');
            expect(result.isInArea, isFalse);
            expect(result.distanceMeters, greaterThan(GPSValidator.maxRadiusMeters));
          },
        );
      });
    });
  });
}

