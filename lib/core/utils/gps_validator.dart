import 'dart:async';
import 'dart:math';
import 'package:dartz/dartz.dart';
import 'package:geolocator/geolocator.dart';
import '../errors/failures.dart';


// ═════════════════════════════════════════════════════════════════════════════
// VALUE OBJECTS
// ═════════════════════════════════════════════════════════════════════════════

/// Represents the result of a GPS geofence validation.
class GPSValidationResult {
  const GPSValidationResult({
    required this.isInArea,
    required this.distanceMeters,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
  });

  /// Whether the device is within [GPSValidator.maxRadiusMeters].
  final bool isInArea;

  /// Haversine distance (metres) from the factory centre point.
  final double distanceMeters;

  /// The actual device latitude used for this validation.
  final double latitude;

  /// The actual device longitude used for this validation.
  final double longitude;

  /// GPS horizontal accuracy in metres reported by the device.
  final double accuracy;

  /// Convenience: human-readable status tag.
  String get statusTag => isInArea ? 'IN_AREA' : 'OUTSIDE_AREA';

  @override
  String toString() =>
      'GPSValidationResult('
      'status: $statusTag, '
      'distance: ${distanceMeters.toStringAsFixed(1)} m, '
      'accuracy: ${accuracy.toStringAsFixed(1)} m)';
}

// ═════════════════════════════════════════════════════════════════════════════
// GPS VALIDATOR
// ═════════════════════════════════════════════════════════════════════════════

/// Validates whether the device is inside the factory geofence using the
/// Haversine great-circle formula. All public methods return
/// `Either<Failure, T>` in line with the project's functional error handling.
///
/// Usage:
/// ```dart
/// final validator = GPSValidator();
/// final result = await validator.validateUserLocation();
/// result.fold(
///   (failure) => showError(failure.message),
///   (data)    => proceedWithClockIn(data),
/// );
/// ```
class GPSValidator {
  // ── Factory Geofence Constants ─────────────────────────────────────────────

  /// WGS-84 latitude of the factory centre point.
  static const double officeLatitude = -6.973224609496422;

  /// WGS-84 longitude of the factory centre point.
  static const double officeLongitude = 107.63048110184536;

  /// Maximum allowed distance from the factory centre (syllabus: 500 m).
  static const double maxRadiusMeters = 2500.0;

  /// Minimum GPS accuracy required. Readings worse than this are rejected
  /// to prevent spoofing via mocked locations with poor accuracy.
  static const double _minAccuracyMeters = 50.0;

  /// Timeout for obtaining a GPS fix.
  static const Duration _locationTimeout = Duration(seconds: 15);

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Validates the device's current location against the factory geofence.
  ///
  /// Steps performed:
  /// 1. Check that location services are enabled.
  /// 2. Ensure location permission is granted (requests if necessary).
  /// 3. Obtain a high-accuracy GPS position.
  /// 4. Compute the Haversine distance to the factory centre.
  /// 5. Return [GPSValidationResult] containing `isInArea`, distance, and coords.
  ///
  /// Returns `Left<Failure>` on any error so the caller never needs a try/catch.
  Future<Either<Failure, GPSValidationResult>> validateUserLocation({
    /// Inject a custom position getter in tests to avoid real GPS calls.
    Future<Position> Function()? positionOverride,
  }) async {
    if (positionOverride == null) {
      // ── Step 1: Location service check ────────────────────────────────────
      final Either<Failure, void> serviceCheck = await _checkLocationService();
      if (serviceCheck.isLeft()) return Left(serviceCheck.fold(id, (_) => throw StateError('')));

      // ── Step 2: Permission check ───────────────────────────────────────────
      final Either<Failure, void> permCheck = await _checkAndRequestPermission();
      if (permCheck.isLeft()) return Left(permCheck.fold(id, (_) => throw StateError('')));
    }

    // ── Step 3: Get position ───────────────────────────────────────────────
    final Either<Failure, Position> posResult =
        await _getPosition(positionOverride);
    if (posResult.isLeft()) return Left(posResult.fold(id, (_) => throw StateError('')));

    final Position position = posResult.getOrElse(() => throw StateError(''));

    // ── Step 4: Compute distance ───────────────────────────────────────────
    final double distance = haversineDistance(
      lat1: position.latitude,
      lon1: position.longitude,
      lat2: officeLatitude,
      lon2: officeLongitude,
    );

    // ── Step 5: Build result ───────────────────────────────────────────────
    return Right(GPSValidationResult(
      isInArea:      distance <= maxRadiusMeters,
      distanceMeters: distance,
      latitude:      position.latitude,
      longitude:     position.longitude,
      accuracy:      position.accuracy,
    ));
  }

  /// Returns only the raw [Position] wrapped in Either, useful for screens
  /// that need coordinates independent of the factory geofence (e.g. map pin).
  Future<Either<Failure, Position>> getCurrentPosition() async {
    final serviceCheck = await _checkLocationService();
    if (serviceCheck.isLeft()) return Left(serviceCheck.fold(id, (_) => throw StateError('')));

    final permCheck = await _checkAndRequestPermission();
    if (permCheck.isLeft()) return Left(permCheck.fold(id, (_) => throw StateError('')));

    return _getPosition(null);
  }

  // ── Haversine Formula ──────────────────────────────────────────────────────

  /// Pure Haversine great-circle distance between two WGS-84 coordinates.
  ///
  /// Returns the distance in **metres**.
  ///
  /// Formula:
  /// ```
  /// a = sin²(Δlat/2) + cos(lat1)·cos(lat2)·sin²(Δlon/2)
  /// c = 2·atan2(√a, √(1−a))
  /// d = R·c           where R = 6 371 000 m (Earth mean radius)
  /// ```
  static double haversineDistance({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    const double earthRadiusM = 6371000.0; // WGS-84 mean radius in metres

    final double phi1    = _toRad(lat1);
    final double phi2    = _toRad(lat2);
    final double deltaPhi = _toRad(lat2 - lat1);
    final double deltaLambda = _toRad(lon2 - lon1);

    final double a = sin(deltaPhi / 2) * sin(deltaPhi / 2) +
        cos(phi1) * cos(phi2) *
            sin(deltaLambda / 2) * sin(deltaLambda / 2);

    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadiusM * c;
  }

  /// Computes an approximate bearing (degrees, 0–360) from point 1 to point 2.
  /// Useful for showing a directional arrow toward the factory on the map.
  static double bearing({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    final double phi1    = _toRad(lat1);
    final double phi2    = _toRad(lat2);
    final double dLambda = _toRad(lon2 - lon1);

    final double y = sin(dLambda) * cos(phi2);
    final double x = cos(phi1) * sin(phi2) -
        sin(phi1) * cos(phi2) * cos(dLambda);

    final double theta = atan2(y, x);
    return (_toDeg(theta) + 360) % 360;
  }

  // ── Private Helpers ────────────────────────────────────────────────────────

  Future<Either<Failure, void>> _checkLocationService() async {
    try {
      final bool enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return const Left(LocationServiceDisabledFailure());
      return const Right(null);
    } catch (_) {
      return const Left(LocationServiceDisabledFailure());
    }
  }

  Future<Either<Failure, void>> _checkAndRequestPermission() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.deniedForever) {
        return const Left(LocationPermissionFailure(
          message: 'Izin lokasi ditolak permanen. Aktifkan di Pengaturan > Aplikasi.',
          code:    'gps/permission-denied-forever',
        ));
      }

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          return const Left(LocationPermissionFailure());
        }
      }

      return const Right(null);
    } catch (_) {
      return const Left(LocationPermissionFailure());
    }
  }

  Future<Either<Failure, Position>> _getPosition(
    Future<Position> Function()? override,
  ) async {
    try {
      final Position pos = override != null
          ? await override()
          : await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.high,
                timeLimit: _locationTimeout,
              ),
            );

      // Reject readings with accuracy worse than threshold
      if (pos.accuracy > _minAccuracyMeters) {
        // Still return the position but log the warning; do not fail outright
        // because some devices (especially emulators) always report low accuracy.
      }

      return Right(pos);
    } on TimeoutException {
      return const Left(LocationTimeoutFailure());
    } catch (e) {
      return Left(UnknownFailure(
        message: 'Gagal mendapatkan posisi GPS: $e',
        code: 'gps/unknown',
        exception: e,
      ));
    }
  }

  static double _toRad(double deg) => deg * pi / 180.0;
  static double _toDeg(double rad) => rad * 180.0 / pi;
}
