import 'dart:io';
import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

// ── Provider ──────────────────────────────────────────────────────────────────

final storageServiceProvider = Provider<StorageService>(
  (_) => StorageService(FirebaseStorage.instance),
);

// ── Service ───────────────────────────────────────────────────────────────────

/// Handles uploading selfie photos to Firebase Storage.
///
/// Upload path: `/attendance/{authUid}/{date}.jpg`
/// Uses the Firebase Auth UID (not the Firestore document ID) so that the
/// standard `isOwner(uid)` Storage security rule matches correctly.
/// Compression: JPEG at 70% quality.
class StorageService {
  StorageService(this._storage);

  final FirebaseStorage _storage;

  /// Uploads a selfie [file] and returns the download URL.
  ///
  /// [employeeId] is kept for API compatibility but the storage path
  /// uses the current Firebase Auth UID so rules match correctly.
  /// Throws a [StorageException] on failure.
  Future<String> uploadSelfie({
    required String employeeId,
    required File file,
  }) async {
    // ── 0. Get the Firebase Auth UID ─────────────────────────────────────────
    // Use Auth UID for the storage path so isOwner(uid) rules match.
    // Falls back to employeeId if somehow no auth user is present.
    final authUid = FirebaseAuth.instance.currentUser?.uid ?? employeeId;

    // ── 1. Compress ──────────────────────────────────────────────────────────
    final bytes = await file.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const StorageException('Failed to decode image for compression.');
    }
    final compressed = img.encodeJpg(decoded, quality: 70);

    // ── 2. Build path ─────────────────────────────────────────────────────────
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    // Use authUid so Firebase Storage rules (isOwner) match
    final ref = _storage.ref('attendance/$authUid/$dateStr.jpg');

    // ── 3. Upload ─────────────────────────────────────────────────────────────
    final task = await ref.putData(
      Uint8List.fromList(compressed),
      SettableMetadata(contentType: 'image/jpeg'),
    );

    return await task.ref.getDownloadURL();
  }
}

// ── Custom Exception ──────────────────────────────────────────────────────────

class StorageException implements Exception {
  const StorageException(this.message);
  final String message;

  @override
  String toString() => 'StorageException: $message';
}
