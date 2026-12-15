import '../../domain/entities/queue_ticket_entity.dart';

class QueueTicketModel extends QueueTicketEntity {
  const QueueTicketModel({
    required super.id,
    required super.tenantId,
    super.customerId,
    super.serviceId,
    super.serviceName,
    super.tenantName,
    super.tenantSlug,
    required super.customerName,
    required super.customerPhone,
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
    DateTime? parseDt(dynamic val) {
      if (val == null) return null;
      return DateTime.tryParse(val.toString());
    }

    final serviceMap = json['services'] is Map<String, dynamic>
        ? json['services'] as Map<String, dynamic>
        : null;
    final tenantMap = json['tenants'] is Map<String, dynamic>
        ? json['tenants'] as Map<String, dynamic>
        : null;

    return QueueTicketModel(
      id: json['id']?.toString() ?? '',
      tenantId: json['tenant_id']?.toString() ?? '',
      customerId: json['customer_id']?.toString(),
      serviceId: json['service_id']?.toString(),
      serviceName: serviceMap?['name']?.toString() ??
          json['service_name']?.toString(),
      tenantName:
          tenantMap?['name']?.toString() ?? json['tenant_name']?.toString(),
      tenantSlug:
          tenantMap?['slug']?.toString() ?? json['tenant_slug']?.toString(),
      customerName: json['customer_name']?.toString() ?? '-',
      customerPhone: json['customer_phone']?.toString() ?? '-',
      queueNumber: (json['queue_number'] as num?)?.toInt() ?? 0,
      queueDate: json['queue_date']?.toString() ?? '',
      bookingTime: parseDt(json['booking_time']),
      type: json['type']?.toString() ?? 'live',
      status: json['status']?.toString() ?? 'waiting',
      recallCount: (json['recall_count'] as num?)?.toInt() ?? 0,
      calledAt: parseDt(json['called_at']),
      servingAt: parseDt(json['serving_at']),
      completedAt: parseDt(json['completed_at']),
      createdAt: parseDt(json['created_at']) ?? DateTime.now(),
    );
  }
}
