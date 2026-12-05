import '../../domain/entities/queue_ticket_entity.dart';
import '../../domain/entities/tenant_entity.dart';
import '../../domain/repositories/queue_repository.dart';
import '../datasources/queue_remote_data_source.dart';

class QueueRepositoryImpl implements QueueRepository {
  final QueueRemoteDataSource remoteDataSource;

  QueueRepositoryImpl(this.remoteDataSource);

  @override
  Future<TenantEntity?> getTenantBySlug(String slug) async {
    return await remoteDataSource.getTenantBySlug(slug);
  }

  @override
  Future<QueueTicketEntity> takeLiveQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
    String? fcmToken,
  }) async {
    return await remoteDataSource.takeLiveQueue(
      tenantId: tenantId,
      customerName: customerName,
      customerPhone: customerPhone,
      serviceId: serviceId,
      fcmToken: fcmToken,
    );
  }

  @override
  Future<QueueTicketEntity> bookQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    required DateTime bookingTime,
    String? serviceId,
    String? fcmToken,
  }) async {
    return await remoteDataSource.bookQueue(
      tenantId: tenantId,
      customerName: customerName,
      customerPhone: customerPhone,
      bookingTime: bookingTime,
      serviceId: serviceId,
      fcmToken: fcmToken,
    );
  }

  @override
  Future<QueueTicketEntity?> getActiveUserQueue(String tenantId) async {
    return await remoteDataSource.getActiveUserQueue(tenantId);
  }

  @override
  Stream<QueueTicketEntity?> streamLiveTicket(String queueId) {
    return remoteDataSource.streamLiveTicket(queueId);
  }

  @override
  Stream<List<QueueTicketEntity>> streamTenantActiveQueues(String tenantId) {
    return remoteDataSource.streamTenantActiveQueues(tenantId);
  }

  @override
  Future<void> cancelQueue(String queueId) async {
    await remoteDataSource.cancelQueue(queueId);
  }
}
