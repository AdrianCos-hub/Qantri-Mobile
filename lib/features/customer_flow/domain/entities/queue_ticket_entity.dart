class QueueTicketEntity {
  final String id;
  final String tenantId;
  final String? customerId;
  final String? serviceId;
  final String? serviceName;
  final String? tenantName;
  final String? tenantSlug;
  final String customerName;
  final String customerPhone;
  final int queueNumber;
  final String queueDate;
  final DateTime? bookingTime;
  final String type;
  final String status;
  final int recallCount;
  final DateTime? calledAt;
  final DateTime? servingAt;
  final DateTime? completedAt;
  final DateTime createdAt;

  const QueueTicketEntity({
    required this.id,
    required this.tenantId,
    this.customerId,
    this.serviceId,
    this.serviceName,
    this.tenantName,
    this.tenantSlug,
    required this.customerName,
    required this.customerPhone,
    required this.queueNumber,
    required this.queueDate,
    this.bookingTime,
    required this.type,
    required this.status,
    required this.recallCount,
    this.calledAt,
    this.servingAt,
    this.completedAt,
    required this.createdAt,
  });

  bool get isActive =>
      status == 'waiting' ||
      status == 'calling' ||
      status == 'called' ||
      status == 'serving';

  bool get isBooking => type == 'booking';
}
