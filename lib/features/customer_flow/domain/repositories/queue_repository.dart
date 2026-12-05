import '../../domain/entities/queue_ticket_entity.dart';
import '../../domain/entities/tenant_entity.dart';

abstract class QueueRepository {
  Future<TenantEntity?> getTenantBySlug(String slug);

  Future<QueueTicketEntity> takeLiveQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
    String? fcmToken,
  });

  Future<QueueTicketEntity> bookQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    required DateTime bookingTime,
    String? serviceId,
    String? fcmToken,
  });

  Future<QueueTicketEntity?> getActiveUserQueue(String tenantId);
  Stream<QueueTicketEntity?> streamLiveTicket(String queueId);
  Stream<List<QueueTicketEntity>> streamTenantActiveQueues(String tenantId);
  Future<void> cancelQueue(String queueId);
}
