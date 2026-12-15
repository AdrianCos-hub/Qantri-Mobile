import '../../domain/entities/queue_ticket_entity.dart';
import '../../domain/entities/tenant_entity.dart';
import '../../domain/repositories/queue_repository.dart';
import '../datasources/queue_remote_data_source.dart';

class QueueRepositoryImpl implements QueueRepository {
  final QueueRemoteDataSource _remoteDataSource;

  QueueRepositoryImpl({QueueRemoteDataSource? remoteDataSource})
      : _remoteDataSource = remoteDataSource ?? QueueRemoteDataSource();

  @override
  Future<List<TenantEntity>> getActiveTenants() =>
      _remoteDataSource.getActiveTenants();

  @override
  Future<TenantEntity> getTenantBySlug(String slug) =>
      _remoteDataSource.getTenantBySlug(slug);

  @override
  Future<List<QueueTicketEntity>> getCustomerActiveTicketsToday(
    String customerId,
  ) =>
      _remoteDataSource.getCustomerActiveTicketsToday(customerId);

  @override
  Future<List<QueueTicketEntity>> getCustomerQueueHistory(
    String customerId,
  ) =>
      _remoteDataSource.getCustomerQueueHistory(customerId);

  @override
  Future<QueueTicketEntity?> getActiveTicketForTenant({
    required String customerId,
    required String tenantId,
    required String queueDate,
  }) =>
      _remoteDataSource.getActiveTicketForTenant(
        customerId: customerId,
        tenantId: tenantId,
        queueDate: queueDate,
      );

  @override
  Future<QueueTicketEntity> takeQueueTicket({
    required String tenantId,
    required String customerId,
    required String serviceId,
    required String customerName,
    required String customerPhone,
    required String type,
    DateTime? bookingTime,
  }) =>
      _remoteDataSource.takeQueueTicket(
        tenantId: tenantId,
        customerId: customerId,
        serviceId: serviceId,
        customerName: customerName,
        customerPhone: customerPhone,
        type: type,
        bookingTime: bookingTime,
      );

  @override
  Future<QueueTicketEntity> getTicketById(String queueId) =>
      _remoteDataSource.getTicketById(queueId);

  @override
  Stream<List<QueueTicketEntity>> streamTenantQueuesToday(
    String tenantId,
    String queueDate,
  ) =>
      _remoteDataSource.streamTenantQueuesToday(tenantId, queueDate);

  @override
  Future<void> cancelTicket(String queueId) =>
      _remoteDataSource.cancelTicket(queueId);
}
