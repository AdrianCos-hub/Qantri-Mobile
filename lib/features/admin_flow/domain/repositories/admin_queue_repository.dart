import '../entities/admin_queue_entity.dart';

abstract class AdminQueueRepository {
  Stream<List<AdminQueueEntity>> streamQueuesToday(String tenantId);
  Future<List<AdminQueueEntity>> getQueuesToday(String tenantId);
  Future<AdminQueueEntity?> callNextQueue(String tenantId);
  Future<void> recallQueue(String queueId);
  Future<void> recallSkippedQueue(String queueId);
  Future<void> startServingQueue(String queueId);
  Future<void> completeQueue(String queueId);
  Future<void> skipQueue(String queueId);
  Future<void> expireSkippedQueue(String queueId);
  Future<AdminQueueEntity> createWalkInQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
  });
  Future<AdminQueueEntity?> verifyTicketByCode({
    required String tenantId,
    required String code,
  });
}
