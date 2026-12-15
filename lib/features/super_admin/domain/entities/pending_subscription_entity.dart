import '../../../subscription/domain/entities/subscription_plan_entity.dart';

class SuperAdminKpiSummary {
  final int totalMerchants;
  final int activeSubscriptions;
  final int pendingVerifications;
  final double estimatedVerifiedRevenue;

  const SuperAdminKpiSummary({
    required this.totalMerchants,
    required this.activeSubscriptions,
    required this.pendingVerifications,
    required this.estimatedVerifiedRevenue,
  });
}

class PendingSubscriptionEntity {
  final String id;
  final String tenantId;
  final String tenantName;
  final String tenantSlug;
  final String planId;
  final String planName;
  final double planPrice;
  final String status;
  final DateTime startsAt;
  final DateTime endsAt;
  final DateTime? quotaResetAt;
  final String? paymentProofUrl;
  final String? rejectionReason;
  final String? notes;
  final DateTime submittedAt;

  const PendingSubscriptionEntity({
    required this.id,
    required this.tenantId,
    required this.tenantName,
    required this.tenantSlug,
    required this.planId,
    required this.planName,
    required this.planPrice,
    required this.status,
    required this.startsAt,
    required this.endsAt,
    this.quotaResetAt,
    this.paymentProofUrl,
    this.rejectionReason,
    this.notes,
    required this.submittedAt,
  });

  bool get isPendingVerification =>
      status == 'pending_verification' || status == 'pending_approval';

  factory PendingSubscriptionEntity.fromJson(Map<String, dynamic> json) {
    final tenantMap = json['tenants'] is Map<String, dynamic>
        ? json['tenants'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final planMap = json['subscription_plans'] is Map<String, dynamic>
        ? json['subscription_plans'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return PendingSubscriptionEntity(
      id: json['id']?.toString() ?? '',
      tenantId: json['tenant_id']?.toString() ?? '',
      tenantName: tenantMap['name']?.toString() ?? 'Tenant Qantri',
      tenantSlug: tenantMap['slug']?.toString() ?? '-',
      planId: json['plan_id']?.toString() ?? planMap['id']?.toString() ?? '',
      planName: planMap['name']?.toString() ?? 'Standard',
      planPrice: (planMap['price'] as num?)?.toDouble() ?? 0.0,
      status: json['status']?.toString() ?? 'trial',
      startsAt:
          DateTime.tryParse(json['starts_at']?.toString() ?? '') ?? DateTime.now(),
      endsAt:
          DateTime.tryParse(json['ends_at']?.toString() ?? '') ?? DateTime.now(),
      quotaResetAt:
          DateTime.tryParse(json['quota_reset_at']?.toString() ?? ''),
      paymentProofUrl: json['payment_proof_url']?.toString(),
      rejectionReason: json['rejection_reason']?.toString(),
      notes: json['notes']?.toString(),
      submittedAt:
          DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
              DateTime.tryParse(json['created_at']?.toString() ?? '') ??
              DateTime.now(),
    );
  }
}

class TenantOverviewEntity {
  final String tenantId;
  final String tenantName;
  final String tenantSlug;
  final String businessType;
  final String? phone;
  final bool isActive;
  final DateTime createdAt;
  final String? subscriptionId;
  final String? planName;
  final double planPrice;
  final String subscriptionStatus;
  final int maxMonthlyQueues;
  final int usedMonthlyQueues;
  final DateTime? endsAt;
  final String? rejectionReason;

  const TenantOverviewEntity({
    required this.tenantId,
    required this.tenantName,
    required this.tenantSlug,
    required this.businessType,
    this.phone,
    required this.isActive,
    required this.createdAt,
    this.subscriptionId,
    this.planName,
    this.planPrice = 0,
    required this.subscriptionStatus,
    this.maxMonthlyQueues = 300,
    this.usedMonthlyQueues = 0,
    this.endsAt,
    this.rejectionReason,
  });

  bool get isUnlimited => maxMonthlyQueues <= 0;

  bool get isExpired {
    if (subscriptionStatus == 'expired' || subscriptionStatus == 'rejected') {
      return true;
    }
    if (endsAt != null && endsAt!.isBefore(DateTime.now())) {
      return true;
    }
    return false;
  }

  String get displayStatus {
    if (isExpired &&
        subscriptionStatus != 'pending_verification' &&
        subscriptionStatus != 'pending_approval') {
      return 'Expired';
    }
    switch (subscriptionStatus) {
      case 'active':
        return 'Aktif';
      case 'trial':
        return 'Trial';
      case 'pending_verification':
      case 'pending_approval':
        return 'Menunggu Verifikasi';
      case 'rejected':
        return 'Ditolak';
      default:
        return 'Expired';
    }
  }

  String get remainingQuotaText {
    if (isUnlimited) {
      return 'Unlimited ($usedMonthlyQueues terpakai)';
    }
    final remaining = (maxMonthlyQueues - usedMonthlyQueues).clamp(0, maxMonthlyQueues);
    return '$remaining / $maxMonthlyQueues tersisa';
  }
}

class PlatformSettingsEntity {
  final String id;
  final String? qrisImageUrl;
  final String qrisMerchantName;
  final String qrisNmid;
  final String bankAccountInfo;
  final DateTime updatedAt;

  const PlatformSettingsEntity({
    required this.id,
    this.qrisImageUrl,
    required this.qrisMerchantName,
    required this.qrisNmid,
    required this.bankAccountInfo,
    required this.updatedAt,
  });

  factory PlatformSettingsEntity.fromJson(Map<String, dynamic> json) {
    return PlatformSettingsEntity(
      id: json['id']?.toString() ?? 'default',
      qrisImageUrl: json['qris_image_url']?.toString(),
      qrisMerchantName:
          json['qris_merchant_name']?.toString() ?? 'QANTRI OFFICIAL',
      qrisNmid: json['qris_nmid']?.toString() ?? 'ID1020039485712',
      bankAccountInfo: json['bank_account_info']?.toString() ??
          'BCA 8820192831 a.n. PT Qantri Digital Nusantara',
      updatedAt:
          DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
              DateTime.now(),
    );
  }
}

class SuperAdminDashboardBundle {
  final SuperAdminKpiSummary kpi;
  final List<PendingSubscriptionEntity> pendingVerifications;
  final List<TenantOverviewEntity> tenants;
  final List<SubscriptionPlanEntity> plans;
  final PlatformSettingsEntity platformSettings;

  const SuperAdminDashboardBundle({
    required this.kpi,
    required this.pendingVerifications,
    required this.tenants,
    required this.plans,
    required this.platformSettings,
  });
}
