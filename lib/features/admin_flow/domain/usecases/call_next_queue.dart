import '../entities/admin_queue_entity.dart';
import '../repositories/admin_queue_repository.dart';

class CallNextQueue {
  final AdminQueueRepository _repository;

  CallNextQueue(this._repository);

  Future<AdminQueueEntity?> call(String tenantId) {
    return _repository.callNextQueue(tenantId);
  }
}
