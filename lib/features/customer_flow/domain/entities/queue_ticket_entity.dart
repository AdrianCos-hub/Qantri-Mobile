class QueueTicketEntity {
  final String id;
  final String tenantId;
  final String? customerId;
  final String? serviceId;
  final String customerName;
  final String customerPhone;
  final String? fcmToken;
  final int queueNumber;
  final DateTime queueDate;
  final DateTime? bookingTime;
  final String type; // 'live' or 'booking'
  final String status; // 'waiting', 'calling', 'serving', 'completed', 'skipped', 'cancelled'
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
    required this.customerName,
    required this.customerPhone,
    this.fcmToken,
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

  String get formattedQueueNumber => 'A-${queueNumber.toString().padLeft(2, '0')}';
}

