import '../../domain/entities/admin_queue_entity.dart';
import '../../domain/repositories/admin_queue_repository.dart';
import '../datasources/admin_queue_data_source.dart';

class AdminQueueRepositoryImpl implements AdminQueueRepository {
  final AdminQueueDataSource _dataSource;

  AdminQueueRepositoryImpl({AdminQueueDataSource? dataSource})
      : _dataSource = dataSource ?? AdminQueueDataSource();

  @override
  Stream<List<AdminQueueEntity>> streamQueuesToday(String tenantId) =>
      _dataSource.streamQueuesToday(tenantId);

  @override
  Future<List<AdminQueueEntity>> getQueuesToday(String tenantId) =>
      _dataSource.getQueuesToday(tenantId);

  @override
  Future<AdminQueueEntity?> callNextQueue(String tenantId) =>
      _dataSource.callNextQueue(tenantId);

  @override
  Future<void> recallQueue(String queueId) => _dataSource.recallQueue(queueId);

  @override
  Future<void> recallSkippedQueue(String queueId) =>
      _dataSource.recallQueue(queueId);

  @override
  Future<void> startServingQueue(String queueId) =>
      _dataSource.startServingQueue(queueId);

  @override
  Future<void> completeQueue(String queueId) =>
      _dataSource.completeQueue(queueId);

  @override
  Future<void> skipQueue(String queueId) => _dataSource.skipQueue(queueId);

  @override
  Future<void> expireSkippedQueue(String queueId) =>
      _dataSource.expireSkippedQueue(queueId);

  @override
  Future<AdminQueueEntity> createWalkInQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
  }) =>
      _dataSource.createWalkInQueue(
        tenantId: tenantId,
        customerName: customerName,
        customerPhone: customerPhone,
        serviceId: serviceId,
      );

  @override
  Future<AdminQueueEntity?> verifyTicketByCode({
    required String tenantId,
    required String code,
  }) =>
      _dataSource.verifyTicketByCode(tenantId: tenantId, code: code);
}
