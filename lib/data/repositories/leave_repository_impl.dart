import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import '../../core/constants/firestore_paths.dart';
import '../../core/errors/failures.dart';
import '../../domain/entities/leave_entity.dart';
import '../../domain/repositories/leave_repository.dart';
import '../models/leave_model.dart';
import 'base/base_repository_impl.dart';

class LeaveRepositoryImpl
    extends BaseRepositoryImpl<
      LeaveEntity,
      CreateLeaveParams,
      UpdateLeaveParams
    >
    implements LeaveRepository {
  LeaveRepositoryImpl(FirebaseFirestore firestore)
      : super(
          firestore: firestore,
          collectionPath: FirestorePaths.leaves,
          fromJson: LeaveModel.fromJson,
          toJsonCreate: (params) => LeaveModel(
            id: '',
            employeeId: params.employeeId,
            type: params.type,
            startDate: params.startDate,
            endDate: params.endDate,
            reason: params.reason,
            status: LeaveStatus.pending,
            attachmentUrl: params.attachmentUrl,
          ).toJson(),
          toJsonUpdate: (params) => {
            if (params.type != null) 'type': params.type!.name,
            if (params.startDate != null) 'startDate': Timestamp.fromDate(params.startDate!),
            if (params.endDate != null) 'endDate': Timestamp.fromDate(params.endDate!),
            if (params.reason != null) 'reason': params.reason,
            if (params.status != null) 'status': params.status!.name,
            if (params.attachmentUrl != null) 'attachmentUrl': params.attachmentUrl,
          },
        );

  @override
  Future<Either<Failure, List<LeaveEntity>>> getByEmployee(String employeeId) async {
    try {
      final snapshot = await firestore
          .collection(collectionPath)
          .where('employeeId', isEqualTo: employeeId)
          .get();

      final entities = snapshot.docs
          .map((doc) => LeaveModel.fromJson({'id': doc.id, ...doc.data()}))
          .toList();

      // Sort descending by startDate in-memory to avoid Firestore composite index requirement
      entities.sort((a, b) => b.startDate.compareTo(a.startDate));

      return Right(entities);
    } on FirebaseException catch (e) {
      return Left(ServerFailure(message: e.message ?? 'Firestore error'));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Stream<List<LeaveEntity>> watchByEmployee(String employeeId) {
    return firestore
        .collection(collectionPath)
        .where('employeeId', isEqualTo: employeeId)
        .snapshots()
        .map((snapshot) {
          final entities = snapshot.docs
              .map((doc) => LeaveModel.fromJson({'id': doc.id, ...doc.data()}))
              .toList();
          // Sort descending by startDate in-memory to avoid Firestore composite index requirement
          entities.sort((a, b) => b.startDate.compareTo(a.startDate));
          return entities;
        });
  }
}
