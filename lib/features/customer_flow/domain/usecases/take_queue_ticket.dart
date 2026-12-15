import '../entities/queue_ticket_entity.dart';
import '../repositories/queue_repository.dart';

class TakeQueueTicket {
  final QueueRepository _repository;

  TakeQueueTicket(this._repository);

  Future<QueueTicketEntity> call({
    required String tenantId,
    required String customerId,
    required String serviceId,
    required String customerName,
    required String customerPhone,
    required String type,
    DateTime? bookingTime,
  }) {
    return _repository.takeQueueTicket(
      tenantId: tenantId,
      customerId: customerId,
      serviceId: serviceId,
      customerName: customerName,
      customerPhone: customerPhone,
      type: type,
      bookingTime: bookingTime,
    );
  }
}
