import '../entities/admin_queue_entity.dart';

abstract class AdminQueueRepository {
  Stream<List<AdminQueueEntity>> streamTodayQueues(String tenantId);
  Future<void> callQueue(String queueId);
  Future<void> startServing(String queueId);
  Future<void> completeQueue(String queueId);
  Future<void> skipQueue(String queueId);
  Future<void> recallQueue(String queueId);
  Future<AdminQueueEntity> createWalkInQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
    String? serviceName,
    double? servicePrice,
  });
  Future<AdminQueueEntity?> getQueueById(String tenantId, String queueIdOrCode);
}
