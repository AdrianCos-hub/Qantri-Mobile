import '../repositories/admin_queue_repository.dart';

class CallNextQueue {
  final AdminQueueRepository repository;

  const CallNextQueue(this.repository);

  Future<void> call(String queueId) async {
    await repository.callQueue(queueId);
  }
}

