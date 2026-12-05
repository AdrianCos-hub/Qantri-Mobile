import '../../domain/entities/admin_queue_entity.dart';
import '../../domain/repositories/admin_queue_repository.dart';
import '../datasources/admin_queue_data_source.dart';

class AdminQueueRepositoryImpl implements AdminQueueRepository {
  final AdminQueueDataSource dataSource;

  AdminQueueRepositoryImpl(this.dataSource);

  @override
  Stream<List<AdminQueueEntity>> streamTodayQueues(String tenantId) {
    return dataSource.streamTodayQueues(tenantId);
  }

  @override
  Future<void> callQueue(String queueId) async {
    await dataSource.updateQueueStatus(
      queueId: queueId,
      status: 'calling',
      extraFields: {'called_at': DateTime.now().toIso8601String()},
    );
  }

  @override
  Future<void> startServing(String queueId) async {
    await dataSource.updateQueueStatus(
      queueId: queueId,
      status: 'serving',
      extraFields: {'serving_at': DateTime.now().toIso8601String()},
    );
  }

  @override
  Future<void> completeQueue(String queueId) async {
    await dataSource.updateQueueStatus(
      queueId: queueId,
      status: 'completed',
      extraFields: {'completed_at': DateTime.now().toIso8601String()},
    );
  }

  @override
  Future<void> skipQueue(String queueId) async {
    await dataSource.updateQueueStatus(
      queueId: queueId,
      status: 'skipped',
    );
  }

  @override
  Future<void> recallQueue(String queueId) async {
    await dataSource.updateQueueStatus(
      queueId: queueId,
      status: 'calling',
      extraFields: {
        'called_at': DateTime.now().toIso8601String(),
        'recall_count': 1,
      },
    );
  }

  @override
  Future<AdminQueueEntity> createWalkInQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
    String? serviceName,
    double? servicePrice,
  }) async {
    return await dataSource.createWalkInQueue(
      tenantId: tenantId,
      customerName: customerName,
      customerPhone: customerPhone,
      serviceId: serviceId,
      serviceName: serviceName,
      servicePrice: servicePrice,
    );
  }

  @override
  Future<AdminQueueEntity?> getQueueById(String tenantId, String queueIdOrCode) {
    return dataSource.getQueueById(tenantId, queueIdOrCode);
  }
}
