class SubscriptionEntity {
  final String id;
  final String tenantId;
  final String plan; // basic | standard | premium
  final DateTime startsAt;
  final DateTime endsAt;
  final String status; // trial | active | expired | pending_approval
  final int usedQueueCount; // total queues used this month

  SubscriptionEntity({
    required this.id,
    required this.tenantId,
    required this.plan,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.usedQueueCount,
  });

  factory SubscriptionEntity.fromJson(Map<String, dynamic> json) => SubscriptionEntity(
        id: (json['id'] ?? '').toString(),
        tenantId: (json['tenant_id'] ?? '').toString(),
        plan: (json['plan'] ?? json['plan_id'] ?? 'standard').toString(),
        startsAt: DateTime.tryParse(json['starts_at']?.toString() ?? '') ?? DateTime.now(),
        endsAt: DateTime.tryParse(json['ends_at']?.toString() ?? '') ?? DateTime.now().add(const Duration(days: 7)),
        status: (json['status'] ?? 'trial').toString(),
        usedQueueCount: (json['used_queue_count'] ?? 0) as int,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tenant_id': tenantId,
        'plan': plan,
        'starts_at': startsAt.toIso8601String(),
        'ends_at': endsAt.toIso8601String(),
        'status': status,
        'used_queue_count': usedQueueCount,
      };
}
