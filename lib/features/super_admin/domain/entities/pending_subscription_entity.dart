class PendingSubscriptionEntity {
  final String id;
  final String tenantId;
  final String tenantName;
  final String? tenantSlug;
  final String? tenantEmail;
  final String? tenantPhone;
  final String planId;
  final String planName;
  final double planPrice;
  final String status; // 'pending_approval', 'active', 'trial', 'expired'
  final DateTime startsAt;
  final DateTime endsAt;
  final String? paymentProofUrl;
  final String? notes;
  final DateTime createdAt;

  const PendingSubscriptionEntity({
    required this.id,
    required this.tenantId,
    required this.tenantName,
    this.tenantSlug,
    this.tenantEmail,
    this.tenantPhone,
    required this.planId,
    required this.planName,
    required this.planPrice,
    required this.status,
    required this.startsAt,
    required this.endsAt,
    this.paymentProofUrl,
    this.notes,
    required this.createdAt,
  });

  factory PendingSubscriptionEntity.fromJson(Map<String, dynamic> json) {
    final tenant = json['tenants'] as Map<String, dynamic>? ?? {};
    final plan = json['subscription_plans'] as Map<String, dynamic>? ?? {};

    return PendingSubscriptionEntity(
      id: json['id'] as String? ?? '',
      tenantId: json['tenant_id'] as String? ?? '',
      tenantName: (tenant['name'] ?? json['tenant_name'] ?? 'Tenant #${(json['tenant_id'] as String? ?? '').substring(0, 6)}').toString(),
      tenantSlug: tenant['slug'] as String?,
      tenantEmail: tenant['email'] as String?,
      tenantPhone: tenant['phone'] as String?,
      planId: json['plan_id'] as String? ?? '',
      planName: (plan['name'] ?? json['plan'] ?? 'Standard').toString(),
      planPrice: ((plan['price'] ?? json['price'] ?? 100000) as num).toDouble(),
      status: json['status'] as String? ?? 'pending_approval',
      startsAt: DateTime.tryParse(json['starts_at']?.toString() ?? '') ?? DateTime.now(),
      endsAt: DateTime.tryParse(json['ends_at']?.toString() ?? '') ?? DateTime.now().add(const Duration(days: 30)),
      paymentProofUrl: json['payment_proof_url'] as String?,
      notes: json['notes'] as String?,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

