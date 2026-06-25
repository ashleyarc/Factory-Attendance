import 'package:equatable/equatable.dart';

// ═════════════════════════════════════════════════════════════════════════════
// BASE FAILURE
// All domain-level failures extend this class. They are value objects, NOT
// exceptions – the presentation layer pattern-matches on them to display
// human-readable messages without catching raw exceptions.
// ═════════════════════════════════════════════════════════════════════════════

abstract class Failure extends Equatable {
  const Failure({required this.message, this.code});

  /// Human-readable description shown in the UI.
  final String message;

  /// Optional machine-readable code for logging / analytics.
  final String? code;

  @override
  List<Object?> get props => [message, code];

  @override
  String toString() => '$runtimeType(code: $code, message: $message)';
}

// ═════════════════════════════════════════════════════════════════════════════
// NETWORK / SERVER FAILURES
// ═════════════════════════════════════════════════════════════════════════════

/// No internet connection detected.
class NetworkFailure extends Failure {
  const NetworkFailure({
    super.message = 'Tidak ada koneksi internet. Periksa jaringan Anda.',
    super.code    = 'network/no-connection',
  });
}

/// Firebase / REST API returned an unexpected error.
class ServerFailure extends Failure {
  const ServerFailure({
    super.message = 'Terjadi kesalahan pada server. Coba lagi nanti.',
    super.code    = 'server/internal-error',
  });
}

/// Firebase request timed out.
class TimeoutFailure extends Failure {
  const TimeoutFailure({
    super.message = 'Permintaan melebihi batas waktu. Periksa koneksi Anda.',
    super.code    = 'network/timeout',
  });
}

// ═════════════════════════════════════════════════════════════════════════════
// AUTH FAILURES
// ═════════════════════════════════════════════════════════════════════════════

/// The user is not authenticated or the session has expired.
class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure({
    super.message = 'Sesi telah berakhir. Silakan masuk kembali.',
    super.code    = 'auth/unauthenticated',
  });
}

/// Wrong email / password combination.
class InvalidCredentialsFailure extends Failure {
  const InvalidCredentialsFailure({
    super.message = 'ID karyawan atau kata sandi salah.',
    super.code    = 'auth/invalid-credentials',
  });
}

/// The account has been disabled by an administrator.
class AccountDisabledFailure extends Failure {
  const AccountDisabledFailure({
    super.message = 'Akun Anda telah dinonaktifkan. Hubungi administrator.',
    super.code    = 'auth/account-disabled',
  });
}

/// Too many failed sign-in attempts; account is temporarily locked.
class TooManyRequestsFailure extends Failure {
  const TooManyRequestsFailure({
    super.message = 'Terlalu banyak percobaan masuk. Coba lagi nanti.',
    super.code    = 'auth/too-many-requests',
  });
}

// ═════════════════════════════════════════════════════════════════════════════
// DATA / CACHE FAILURES
// ═════════════════════════════════════════════════════════════════════════════

/// Requested Firestore document was not found.
class NotFoundFailure extends Failure {
  const NotFoundFailure({
    String? message,
    super.code = 'data/not-found',
  }) : super(message: message ?? 'Data tidak ditemukan.');
}

/// JSON parsing / deserialization failed.
class ParseFailure extends Failure {
  const ParseFailure({
    super.message = 'Gagal membaca data dari server.',
    super.code    = 'data/parse-error',
  });
}

/// Local Hive / SQLite read or write failed.
class CacheFailure extends Failure {
  const CacheFailure({
    super.message = 'Gagal membaca data lokal. Coba hapus cache aplikasi.',
    super.code    = 'cache/read-write-error',
  });
}

/// Offline queue is full and cannot accept more pending records.
class QueueFullFailure extends Failure {
  const QueueFullFailure({
    super.message = 'Antrean sinkronisasi penuh. Hubungkan ke internet untuk mengirim data.',
    super.code    = 'cache/queue-full',
  });
}

// ═════════════════════════════════════════════════════════════════════════════
// ATTENDANCE FAILURES
// ═════════════════════════════════════════════════════════════════════════════

/// Employee has already clocked in today.
class AlreadyCheckedInFailure extends Failure {
  const AlreadyCheckedInFailure({
    super.message = 'Anda sudah melakukan absen masuk hari ini.',
    super.code    = 'attendance/already-checked-in',
  });
}

/// Employee tried to clock out without clocking in first.
class NotCheckedInFailure extends Failure {
  const NotCheckedInFailure({
    super.message = 'Anda belum melakukan absen masuk.',
    super.code    = 'attendance/not-checked-in',
  });
}

/// Employee has already clocked out today.
class AlreadyCheckedOutFailure extends Failure {
  const AlreadyCheckedOutFailure({
    super.message = 'Anda sudah melakukan absen keluar hari ini.',
    super.code    = 'attendance/already-checked-out',
  });
}

// ═════════════════════════════════════════════════════════════════════════════
// GPS / GEOFENCE FAILURES
// ═════════════════════════════════════════════════════════════════════════════

/// Device location is outside the 500 m factory geofence.
class OutOfRangeFailure extends Failure {
  const OutOfRangeFailure({
    super.message = 'Lokasi Anda berada di luar area pabrik (radius 500 m).',
    super.code    = 'gps/out-of-range',
  });

  /// Named constructor that includes the actual distance in the message.
  factory OutOfRangeFailure.withDistance(double distanceMeters) {
    return OutOfRangeFailure(
      message:
          'Lokasi terlalu jauh (${distanceMeters.toStringAsFixed(0)} m). '
          'Batas area pabrik: 500 m.',
    );
  }
}

/// Location permission was denied by the user.
class LocationPermissionFailure extends Failure {
  const LocationPermissionFailure({
    super.message = 'Izin lokasi diperlukan. Aktifkan di pengaturan aplikasi.',
    super.code    = 'gps/permission-denied',
  });
}

/// Location services are disabled on the device.
class LocationServiceDisabledFailure extends Failure {
  const LocationServiceDisabledFailure({
    super.message = 'Layanan GPS dinonaktifkan. Aktifkan GPS di pengaturan perangkat.',
    super.code    = 'gps/service-disabled',
  });
}

/// GPS fix could not be obtained within the timeout period.
class LocationTimeoutFailure extends Failure {
  const LocationTimeoutFailure({
    super.message = 'Gagal mendapatkan lokasi GPS. Pindah ke area terbuka dan coba lagi.',
    super.code    = 'gps/timeout',
  });
}

// ═════════════════════════════════════════════════════════════════════════════
// CAMERA FAILURES
// ═════════════════════════════════════════════════════════════════════════════

/// Camera permission was denied by the user.
class CameraPermissionFailure extends Failure {
  const CameraPermissionFailure({
    super.message = 'Izin kamera diperlukan untuk absen. Aktifkan di pengaturan aplikasi.',
    super.code    = 'camera/permission-denied',
  });
}

/// Camera hardware is not available or failed to initialize.
class CameraInitFailure extends Failure {
  const CameraInitFailure({
    super.message = 'Kamera tidak tersedia. Restart aplikasi dan coba lagi.',
    super.code    = 'camera/init-failed',
  });
}

/// The captured photo could not be saved to disk.
class PhotoSaveFailure extends Failure {
  const PhotoSaveFailure({
    super.message = 'Gagal menyimpan foto. Periksa ruang penyimpanan perangkat.',
    super.code    = 'camera/save-failed',
  });
}

/// Photo upload to Firebase Storage failed.
class PhotoUploadFailure extends Failure {
  const PhotoUploadFailure({
    super.message = 'Gagal mengunggah foto. Periksa koneksi internet Anda.',
    super.code    = 'camera/upload-failed',
  });
}

// ═════════════════════════════════════════════════════════════════════════════
// FACE DETECTION FAILURES
// ═════════════════════════════════════════════════════════════════════════════

/// ML Kit could not detect any face in the frame.
class NoFaceDetectedFailure extends Failure {
  const NoFaceDetectedFailure({
    super.message = 'Wajah tidak terdeteksi. Arahkan wajah ke kamera.',
    super.code    = 'face/no-face-detected',
  });
}

/// ML Kit detected more than one face in the frame.
class MultipleFacesFailure extends Failure {
  const MultipleFacesFailure({
    super.message = 'Lebih dari satu wajah terdeteksi. Pastikan hanya wajah Anda di frame.',
    super.code    = 'face/multiple-faces',
  });
}

/// The image failed the sharpness / blur threshold check.
class BlurryImageFailure extends Failure {
  const BlurryImageFailure({
    super.message = 'Gambar terlalu buram. Tahan kamera dengan stabil dan coba lagi.',
    super.code    = 'face/blurry-image',
  });
}

/// The ambient lighting is insufficient for reliable face detection.
class PoorLightingFailure extends Failure {
  const PoorLightingFailure({
    super.message = 'Pencahayaan kurang. Pindah ke area yang lebih terang.',
    super.code    = 'face/poor-lighting',
  });
}

/// ML Kit failed to process the image frame (internal error).
class FaceDetectionProcessFailure extends Failure {
  const FaceDetectionProcessFailure({
    super.message = 'Gagal memproses deteksi wajah. Coba lagi.',
    super.code    = 'face/process-error',
  });
}

// ═════════════════════════════════════════════════════════════════════════════
// STORAGE / EXPORT FAILURES
// ═════════════════════════════════════════════════════════════════════════════

/// CSV / PDF export failed.
class ExportFailure extends Failure {
  const ExportFailure({
    super.message = 'Gagal mengekspor laporan. Coba lagi.',
    super.code    = 'export/failed',
  });
}

/// File sharing intent failed.
class ShareFailure extends Failure {
  const ShareFailure({
    super.message = 'Gagal berbagi file. Coba lagi.',
    super.code    = 'export/share-failed',
  });
}

// ═════════════════════════════════════════════════════════════════════════════
// NOTIFICATION FAILURES
// ═════════════════════════════════════════════════════════════════════════════

/// FCM token could not be retrieved.
class FcmTokenFailure extends Failure {
  const FcmTokenFailure({
    super.message = 'Gagal mendapatkan token notifikasi. Notifikasi push mungkin tidak berfungsi.',
    super.code    = 'fcm/token-error',
  });
}

/// Push notification permission was denied.
class NotificationPermissionFailure extends Failure {
  const NotificationPermissionFailure({
    super.message = 'Izin notifikasi diperlukan. Aktifkan di pengaturan aplikasi.',
    super.code    = 'fcm/permission-denied',
  });
}

// ═════════════════════════════════════════════════════════════════════════════
// CATCH-ALL
// ═════════════════════════════════════════════════════════════════════════════

/// Unhandled / unexpected error. Always log the original [exception] for
/// debugging even though it is not exposed to the UI.
class UnknownFailure extends Failure {
  const UnknownFailure({
    super.message = 'Terjadi kesalahan yang tidak diketahui. Coba lagi.',
    super.code    = 'unknown',
    this.exception,
  });

  /// The original exception that caused this failure (for logging only).
  final Object? exception;

  @override
  List<Object?> get props => [message, code, exception];
}
