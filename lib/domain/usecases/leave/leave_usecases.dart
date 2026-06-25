import 'package:dartz/dartz.dart';
import '../../../core/errors/failures.dart';
import '../../entities/leave_entity.dart';
import '../../repositories/leave_repository.dart';
import '../base/base_usecase.dart';

class SubmitLeaveUseCase extends BaseUseCase<LeaveEntity, CreateLeaveParams> {
  const SubmitLeaveUseCase(this._repository);

  final LeaveRepository _repository;

  @override
  Future<Either<Failure, LeaveEntity>> call(CreateLeaveParams params) =>
      _repository.create(params);
}

class GetEmployeeLeavesUseCase extends BaseUseCase<List<LeaveEntity>, String> {
  const GetEmployeeLeavesUseCase(this._repository);

  final LeaveRepository _repository;

  @override
  Future<Either<Failure, List<LeaveEntity>>> call(String employeeId) =>
      _repository.getByEmployee(employeeId);
}
