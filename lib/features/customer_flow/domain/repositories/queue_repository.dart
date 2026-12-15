import '../entities/queue_ticket_entity.dart';
import '../entities/tenant_entity.dart';

abstract class QueueRepository {
  Future<List<TenantEntity>> getActiveTenants();
  Future<TenantEntity> getTenantBySlug(String slug);
  Future<List<QueueTicketEntity>> getCustomerActiveTicketsToday(
    String customerId,
  );
  Future<List<QueueTicketEntity>> getCustomerQueueHistory(
    String customerId,
  );
  Future<QueueTicketEntity?> getActiveTicketForTenant({
    required String customerId,
    required String tenantId,
    required String queueDate,
  });
  Future<QueueTicketEntity> takeQueueTicket({
    required String tenantId,
    required String customerId,
    required String serviceId,
    required String customerName,
    required String customerPhone,
    required String type,
    DateTime? bookingTime,
  });
  Future<QueueTicketEntity> getTicketById(String queueId);
  Stream<List<QueueTicketEntity>> streamTenantQueuesToday(
    String tenantId,
    String queueDate,
  );
  Future<void> cancelTicket(String queueId);
}
