import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:dartz/dartz.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/firestore_paths.dart';
import '../../core/errors/failures.dart';
import '../../domain/entities/employee_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/employee_model.dart';

class AuthRepositoryImpl implements AuthRepository {
  final firebase_auth.FirebaseAuth _firebaseAuth;
  final FirebaseFirestore _firestore;

  AuthRepositoryImpl({
    firebase_auth.FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
  })  : _firebaseAuth = firebaseAuth ?? firebase_auth.FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _employeesCollection =>
      _firestore.collection(FirestorePaths.employees);

  @override
  Future<Either<Failure, EmployeeEntity>> login({
    required String employeeNumber,
    required String password,
  }) async {
    try {
      // 1. Search for the employee document with the given employeeNumber (ID Karyawan)
      final querySnapshot = await _employeesCollection
          .where('employeeNumber', isEqualTo: employeeNumber.trim())
          .limit(1)
          .get();

      if (querySnapshot.docs.isEmpty) {
        return const Left(NotFoundFailure(message: 'ID Karyawan tidak terdaftar.'));
      }

      final doc = querySnapshot.docs.first;
      final email = doc.data()['email'] as String?;

      if (email == null || email.isEmpty) {
        return const Left(UnauthorizedFailure(
          message: 'Akun ini tidak memiliki email yang terdaftar.',
        ));
      }

      // 2. Perform Firebase Authentication using the retrieved email and user password
      await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // 3. Return the mapped EmployeeEntity
      final employee = EmployeeModel.fromJson({'id': doc.id, ...doc.data()});
      return Right(employee);
    } on firebase_auth.FirebaseAuthException catch (e) {
      return Left(ServerFailure(
        message: _mapFirebaseAuthErrorCode(e.code),
      ));
    } catch (e) {
      return Left(UnknownFailure(message: 'Terjadi kesalahan: $e'));
    }
  }

  @override
  Future<Either<Failure, void>> logout() async {
    try {
      await _firebaseAuth.signOut();
      return const Right(null);
    } catch (e) {
      return Left(UnknownFailure(message: 'Gagal keluar: $e'));
    }
  }

  @override
  Future<Either<Failure, EmployeeEntity?>> getCurrentUser() async {
    try {
      final currentUser = _firebaseAuth.currentUser;
      if (currentUser == null) return const Right(null);

      // Find the employee document in Firestore matching the logged-in email
      final querySnapshot = await _employeesCollection
          .where('email', isEqualTo: currentUser.email)
          .limit(1)
          .get();

      if (querySnapshot.docs.isEmpty) return const Right(null);

      final doc = querySnapshot.docs.first;
      final employee = EmployeeModel.fromJson({'id': doc.id, ...doc.data()});
      return Right(employee);
    } catch (e) {
      return Left(UnknownFailure(message: 'Gagal mengambil sesi aktif: $e'));
    }
  }

  @override
  Future<Either<Failure, List<EmployeeEntity>>> getAllEmployees() async {
    try {
      final snapshot = await _employeesCollection.get();
      final employees = snapshot.docs.map((doc) {
        return EmployeeModel.fromJson({'id': doc.id, ...doc.data()});
      }).toList();
      return Right(employees);
    } catch (e) {
      return Left(UnknownFailure(message: 'Gagal memuat karyawan: $e'));
    }
  }

  @override
  Future<Either<Failure, EmployeeEntity>> createEmployee({
    required EmployeeEntity employee,
    required String password,
  }) async {
    try {
      // 0. Check if employeeNumber already exists
      final dupNumberQuery = await _employeesCollection
          .where('employeeNumber', isEqualTo: employee.employeeNumber.trim())
          .limit(1)
          .get();
      if (dupNumberQuery.docs.isNotEmpty) {
        return const Left(ServerFailure(message: 'ID Karyawan sudah terdaftar.'));
      }

      // Check if email already exists in Firestore
      final dupEmailQuery = await _employeesCollection
          .where('email', isEqualTo: employee.email!.trim())
          .limit(1)
          .get();
      if (dupEmailQuery.docs.isNotEmpty) {
        return const Left(ServerFailure(message: 'Email sudah terdaftar.'));
      }

      // 1. Create user in Firebase Auth using a named secondary FirebaseApp.
      // We reuse the same app instance (never call .delete()) because deleting
      // a secondary app closes shared gRPC channels and crashes Firestore on
      // the default app with "firebaseApp was deleted".
      const String tempAppName = 'temp_create_employee_v2';
      FirebaseApp tempApp;
      try {
        tempApp = Firebase.app(tempAppName);
      } catch (_) {
        tempApp = await Firebase.initializeApp(
          name: tempAppName,
          options: Firebase.app().options,
        );
      }
      final tempAuth = firebase_auth.FirebaseAuth.instanceFor(app: tempApp);
      try {
        await tempAuth.createUserWithEmailAndPassword(
          email: employee.email!,
          password: password,
        );
      } on firebase_auth.FirebaseAuthException catch (e) {
        if (e.code != 'email-already-in-use') rethrow;
      }

      // 2. Save profile in Firestore
      final newDoc = _employeesCollection.doc();
      final employeeModel = EmployeeModel(
        id: newDoc.id,
        employeeNumber: employee.employeeNumber,
        fullName: employee.fullName,
        role: employee.role,
        departmentId: employee.departmentId,
        shiftId: employee.shiftId,
        email: employee.email,
        phoneNumber: employee.phoneNumber,
        isActive: employee.isActive,
      );

      final data = employeeModel.toJson();
      data['createdAt'] = FieldValue.serverTimestamp();
      data['updatedAt'] = FieldValue.serverTimestamp();
      
      await newDoc.set(data);

      return Right(employeeModel);
    } on firebase_auth.FirebaseAuthException catch (e) {
      return Left(ServerFailure(message: _mapFirebaseAuthErrorCode(e.code)));
    } catch (e) {
      return Left(UnknownFailure(message: 'Gagal membuat karyawan: $e'));
    }
  }

  @override
  Stream<List<EmployeeEntity>> watchAllEmployees() {
    return _employeesCollection.snapshots().map((snapshot) => snapshot.docs.map((doc) {
          return EmployeeModel.fromJson({'id': doc.id, ...doc.data()});
        }).toList());
  }

  /// Maps Firebase Auth error codes to user-friendly Indonesian messages.
  String _mapFirebaseAuthErrorCode(String code) {
    return switch (code) {
      'invalid-email' => 'Format email akun tidak valid.',
      'user-disabled' => 'Akun karyawan telah dinonaktifkan oleh admin.',
      'user-not-found' => 'Akun karyawan tidak ditemukan.',
      'wrong-password' => 'Kata sandi yang dimasukkan salah.',
      'invalid-credential' => 'ID Karyawan atau kata sandi salah.',
      'network-request-failed' => 'Koneksi internet terputus. Silakan coba lagi.',
      _ => 'Otentikasi gagal: $code',
    };
  }

  Future<void> seedDummyEmployees() async {
    // 1. Check if already seeded via SharedPreferences to optimize startup time
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('dummy_employees_seeded_v4') ?? false) {
      debugPrint('[SEED] Dummy employees already seeded (v4). Skipping.');
      return;
    }

    final List<Map<String, dynamic>> dummyEmployees = [
      {
        'employeeNumber': 'EMP-001',
        'fullName': 'Budi Santoso',
        'email': 'budi@factory.com',
        'password': 'password123',
        'role': 'operator',
        'departmentId': 'dept-production',
        'shiftId': 'shift-morning',
        'isActive': true,
      },
      {
        'employeeNumber': 'EMP-002',
        'fullName': 'Siti Rahma',
        'email': 'siti@factory.com',
        'password': 'password123',
        'role': 'supervisor',
        'departmentId': 'dept-qc',
        'shiftId': 'shift-morning',
        'isActive': true,
      },
      {
        'employeeNumber': 'EMP-003',
        'fullName': 'Agus Admin',
        'email': 'admin@factory.com',
        'password': 'password123',
        'role': 'admin',
        'departmentId': 'dept-hr',
        'shiftId': 'shift-morning',
        'isActive': true,
      }
    ];

    final adminAccount = dummyEmployees.firstWhere((e) => e['role'] == 'admin');
    final adminEmail = adminAccount['email'] as String;
    final adminPassword = adminAccount['password'] as String;

    // Use a secondary Firebase App for all seeding actions to avoid interfering with
    // the primary app's authentication state.
    // We reuse the app instance if it already exists, and we DO NOT delete it,
    // as calling .delete() on a secondary app can close shared gRPC connections 
    // on the default Firebase app, throwing 'firebaseApp was deleted'.
    FirebaseApp tempAdminApp;
    try {
      tempAdminApp = Firebase.app('temp_seed_admin');
    } catch (_) {
      tempAdminApp = await Firebase.initializeApp(
        name: 'temp_seed_admin',
        options: Firebase.app().options,
      );
    }

    final tempAdminAuth = firebase_auth.FirebaseAuth.instanceFor(app: tempAdminApp);
    final tempAdminFirestore = FirebaseFirestore.instanceFor(app: tempAdminApp);

    try {
      // 1. Create or log in to the admin account on the secondary App instance
      try {
        await tempAdminAuth.createUserWithEmailAndPassword(
          email: adminEmail,
          password: adminPassword,
        );
        debugPrint('[SEED] Created admin account successfully on secondary app.');
      } on firebase_auth.FirebaseAuthException catch (e) {
        if (e.code == 'email-already-in-use') {
          await tempAdminAuth.signInWithEmailAndPassword(
            email: adminEmail,
            password: adminPassword,
          );
          debugPrint('[SEED] Logged in as admin on secondary app.');
        } else {
          rethrow;
        }
      }

      final Map<String, String> empDocIds = {};

      // 2. Query and seed employee documents
      for (final dummy in dummyEmployees) {
        try {
          final email = dummy['email'] as String;
          final employeeNumber = dummy['employeeNumber'] as String;

          final docQuery = await tempAdminFirestore.collection('employees')
              .where('employeeNumber', isEqualTo: employeeNumber)
              .limit(1)
              .get();

          String docId;
          if (docQuery.docs.isEmpty) {
            // Create user in Firebase Auth using a separate secondary app if it's not the admin
            if (dummy['role'] != 'admin') {
              final String tempEmpAppName = 'temp_seed_emp_$employeeNumber';
              FirebaseApp tempEmpApp;
              try {
                tempEmpApp = Firebase.app(tempEmpAppName);
              } catch (_) {
                tempEmpApp = await Firebase.initializeApp(
                  name: tempEmpAppName,
                  options: Firebase.app().options,
                );
              }
              try {
                final tempEmpAuth = firebase_auth.FirebaseAuth.instanceFor(app: tempEmpApp);
                await tempEmpAuth.createUserWithEmailAndPassword(
                  email: email,
                  password: dummy['password'] as String,
                );
                debugPrint('[SEED] Created auth account for $email');
              } on firebase_auth.FirebaseAuthException catch (e) {
                if (e.code != 'email-already-in-use') rethrow;
              }
            }

            final data = Map<String, dynamic>.from(dummy)..remove('password');
            data['createdAt'] = FieldValue.serverTimestamp();
            data['updatedAt'] = FieldValue.serverTimestamp();
            
            final docRef = await tempAdminFirestore.collection('employees').add(data);
            docId = docRef.id;
            debugPrint('[SEED] Created employee document for $email');
          } else {
            docId = docQuery.docs.first.id;
          }
          empDocIds[employeeNumber] = docId;
        } catch (e) {
          debugPrint('[SEED] Error seeding user ${dummy['email']}: $e');
        }
      }

      final budiId = empDocIds['EMP-001'];
      final sitiId = empDocIds['EMP-002'];
      if (budiId != null && sitiId != null) {
        await _seedDummyAttendances(tempAdminFirestore, budiId, sitiId);
        await _seedDummyLeaves(tempAdminFirestore, budiId, sitiId);
      }

      // Mark seeding as complete in SharedPreferences
      await prefs.setBool('dummy_employees_seeded_v4', true);
      debugPrint('[SEED] Seeding process completed successfully and flagged (v4).');
    } catch (e) {
      debugPrint('[SEED] Error during seeding process: $e');
      rethrow;
    }
  }

  Future<void> _seedDummyAttendances(FirebaseFirestore firestoreInstance, String budiId, String sitiId) async {
    final attendancesCollection = firestoreInstance.collection('attendances');

    // NOTE: No collection-level guard here — we rely on the SharedPreferences
    // version flag (dummy_employees_seeded_v4) in seedDummyEmployees() to
    // prevent duplicate runs. Each attendance document uses a deterministic
    // docId (employeeId_YYYY-MM-DD) so repeated writes are safely idempotent.
    debugPrint('[SEED] Seeding dummy attendance records...');

    final now = DateTime.now();
    // Seed Budi: 5 days of attendance (last 5 days)
    for (int i = 0; i < 5; i++) {
      final day = now.subtract(Duration(days: i));
      final dateStr = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
      final docId = '${budiId}_$dateStr';

      // Check-in at 07:50 - 08:15 AM
      final isLate = i == 1 || i == 3;
      final checkInHour = isLate ? 8 : 7;
      final checkInMinute = isLate ? (i == 1 ? 15 : 10) : 52;

      final checkInTime = DateTime(day.year, day.month, day.day, checkInHour, checkInMinute);
      final checkOutTime = DateTime(day.year, day.month, day.day, 17, 0); // 5:00 PM

      final status = isLate ? 'late' : 'present';

      await attendancesCollection.doc(docId).set({
        'employeeId': budiId,
        'date': Timestamp.fromDate(DateTime(day.year, day.month, day.day)),
        'checkInTime': Timestamp.fromDate(checkInTime),
        'checkOutTime': Timestamp.fromDate(checkOutTime),
        'checkInLocation': '-6.20008,106.84513',
        'checkOutLocation': '-6.20015,106.84520',
        'status': status,
        'workingMinutes': checkOutTime.difference(checkInTime).inMinutes,
        'photoUrl': i == 0 ? 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?fit=crop&w=200&h=200' : null, // real-looking photo
        'notes': isLate ? 'Terlambat karena macet jalanan' : 'Tepat waktu',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    // Seed Siti: 4 days of attendance (last 4 days)
    for (int i = 0; i < 4; i++) {
      final day = now.subtract(Duration(days: i));
      final dateStr = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
      final docId = '${sitiId}_$dateStr';

      final checkInTime = DateTime(day.year, day.month, day.day, 7, 55);
      final checkOutTime = DateTime(day.year, day.month, day.day, 17, 5);

      await attendancesCollection.doc(docId).set({
        'employeeId': sitiId,
        'date': Timestamp.fromDate(DateTime(day.year, day.month, day.day)),
        'checkInTime': Timestamp.fromDate(checkInTime),
        'checkOutTime': Timestamp.fromDate(checkOutTime),
        'checkInLocation': '-6.20008,106.84513',
        'checkOutLocation': '-6.20015,106.84520',
        'status': 'present',
        'workingMinutes': checkOutTime.difference(checkInTime).inMinutes,
        'photoUrl': null,
        'notes': 'Hadir tepat waktu',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    debugPrint('[SEED] Dummy attendance records seeded successfully.');
  }

  Future<void> _seedDummyLeaves(FirebaseFirestore firestoreInstance, String budiId, String sitiId) async {
    final leavesCollection = firestoreInstance.collection('leaves');

    // NOTE: No collection-level guard here — the version flag in
    // seedDummyEmployees() ensures this only runs once per installation.
    debugPrint('[SEED] Seeding dummy leave requests...');

    final now = DateTime.now();

    // 1. Approved leave for Budi: 2 days ago
    final leave1Start = now.subtract(const Duration(days: 4));
    final leave1End = now.subtract(const Duration(days: 3));
    await leavesCollection.add({
      'employeeId': budiId,
      'type': 'sick',
      'startDate': Timestamp.fromDate(DateTime(leave1Start.year, leave1Start.month, leave1Start.day)),
      'endDate': Timestamp.fromDate(DateTime(leave1End.year, leave1End.month, leave1End.day)),
      'reason': 'Sakit demam dan flu, disarankan istirahat dokter',
      'status': 'approved',
      'attachmentUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // 2. Pending leave for Siti: next week
    final leave2Start = now.add(const Duration(days: 3));
    final leave2End = now.add(const Duration(days: 5));
    await leavesCollection.add({
      'employeeId': sitiId,
      'type': 'annual',
      'startDate': Timestamp.fromDate(DateTime(leave2Start.year, leave2Start.month, leave2Start.day)),
      'endDate': Timestamp.fromDate(DateTime(leave2End.year, leave2End.month, leave2End.day)),
      'reason': 'Cuti tahunan untuk keperluan acara keluarga di luar kota',
      'status': 'pending',
      'attachmentUrl': null,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    debugPrint('[SEED] Dummy leave requests seeded successfully.');
  }

  @override
  Future<Either<Failure, void>> updateEmployee({
    required String employeeId,
    required Map<String, dynamic> data,
  }) async {
    try {
      await _employeesCollection.doc(employeeId).update(data);
      return const Right(null);
    } catch (e) {
      return Left(UnknownFailure(message: 'Gagal memperbarui data karyawan: $e'));
    }
  }
}
