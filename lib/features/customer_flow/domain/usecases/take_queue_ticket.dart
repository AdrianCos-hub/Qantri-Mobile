import '../entities/queue_ticket_entity.dart';
import '../repositories/queue_repository.dart';

class TakeQueueTicket {
  final QueueRepository repository;
  const TakeQueueTicket(this.repository);

  Future<QueueTicketEntity> call({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
    String? fcmToken,
  }) async {
    return await repository.takeLiveQueue(
      tenantId: tenantId,
      customerName: customerName,
      customerPhone: customerPhone,
      serviceId: serviceId,
      fcmToken: fcmToken,
    );
  }
}

