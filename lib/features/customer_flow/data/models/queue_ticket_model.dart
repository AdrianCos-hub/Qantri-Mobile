import '../../domain/entities/queue_ticket_entity.dart';

class QueueTicketModel extends QueueTicketEntity {
  const QueueTicketModel({
    required super.id,
    required super.tenantId,
    super.customerId,
    super.serviceId,
    required super.customerName,
    required super.customerPhone,
    super.fcmToken,
    required super.queueNumber,
    required super.queueDate,
    super.bookingTime,
    required super.type,
    required super.status,
    required super.recallCount,
    super.calledAt,
    super.servingAt,
    super.completedAt,
    required super.createdAt,
  });

  factory QueueTicketModel.fromJson(Map<String, dynamic> json) {
    return QueueTicketModel(
      id: json['id'] as String,
      tenantId: json['tenant_id'] as String,
      customerId: json['customer_id'] as String?,
      serviceId: json['service_id'] as String?,
      customerName: json['customer_name'] as String? ?? '',
      customerPhone: json['customer_phone'] as String? ?? '',
      fcmToken: json['fcm_token'] as String?,
      queueNumber: json['queue_number'] as int? ?? 0,
      queueDate: DateTime.parse(json['queue_date'] as String),
      bookingTime: json['booking_time'] != null
          ? DateTime.parse(json['booking_time'] as String)
          : null,
      type: json['type'] as String? ?? 'live',
      status: json['status'] as String? ?? 'waiting',
      recallCount: json['recall_count'] as int? ?? 0,
      calledAt: json['called_at'] != null
          ? DateTime.parse(json['called_at'] as String)
          : null,
      servingAt: json['serving_at'] != null
          ? DateTime.parse(json['serving_at'] as String)
          : null,
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tenant_id': tenantId,
      'customer_id': customerId,
      'service_id': serviceId,
      'customer_name': customerName,
      'customer_phone': customerPhone,
      'fcm_token': fcmToken,
      'queue_number': queueNumber,
      'queue_date': queueDate.toIso8601String().substring(0, 10),
      'booking_time': bookingTime?.toIso8601String(),
      'type': type,
      'status': status,
      'recall_count': recallCount,
      'called_at': calledAt?.toIso8601String(),
      'serving_at': servingAt?.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }
}

