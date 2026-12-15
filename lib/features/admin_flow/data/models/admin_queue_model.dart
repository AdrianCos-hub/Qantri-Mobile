import '../../domain/entities/admin_queue_entity.dart';

class AdminQueueModel extends AdminQueueEntity {
  const AdminQueueModel({
    required super.id,
    required super.tenantId,
    super.customerId,
    super.serviceId,
    super.serviceName,
    super.servicePrefix,
    required super.customerName,
    required super.customerPhone,
    required super.queueNumber,
    required super.queueDate,
    required super.type,
    required super.status,
    required super.recallCount,
    super.calledAt,
    super.servingAt,
    super.skippedAt,
    super.completedAt,
    required super.createdAt,
  });

  factory AdminQueueModel.fromJson(Map<String, dynamic> json) {
    DateTime? parseDt(dynamic val) {
      if (val == null) return null;
      return DateTime.tryParse(val.toString());
    }

    final serviceMap = json['services'] is Map<String, dynamic>
        ? json['services'] as Map<String, dynamic>
        : null;
    final rawPrefix = serviceMap?['prefix_code']?.toString().trim().toUpperCase();

    return AdminQueueModel(
      id: json['id']?.toString() ?? '',
      tenantId: json['tenant_id']?.toString() ?? '',
      customerId: json['customer_id']?.toString(),
      serviceId: json['service_id']?.toString(),
      serviceName: serviceMap?['name']?.toString(),
      servicePrefix:
          (rawPrefix != null && rawPrefix.isNotEmpty) ? rawPrefix : 'A',
      customerName: json['customer_name']?.toString() ?? '-',
      customerPhone: json['customer_phone']?.toString() ?? '-',
      queueNumber: (json['queue_number'] as num?)?.toInt() ?? 0,
      queueDate: json['queue_date']?.toString() ?? '',
      type: json['type']?.toString() ?? 'live',
      status: json['status']?.toString() ?? 'waiting',
      recallCount: (json['recall_count'] as num?)?.toInt() ?? 0,
      calledAt: parseDt(json['called_at']),
      servingAt: parseDt(json['serving_at']),
      skippedAt: parseDt(json['skipped_at']),
      completedAt: parseDt(json['completed_at']),
      createdAt: parseDt(json['created_at']) ?? DateTime.now(),
    );
  }
}
