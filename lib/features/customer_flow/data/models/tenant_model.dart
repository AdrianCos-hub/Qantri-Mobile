import '../../domain/entities/tenant_entity.dart';

class ServiceModel extends ServiceEntity {
  const ServiceModel({
    required super.id,
    required super.tenantId,
    required super.name,
    required super.durationMinutes,
    required super.price,
    required super.isActive,
  });

  factory ServiceModel.fromJson(Map<String, dynamic> json) {
    return ServiceModel(
      id: json['id']?.toString() ?? '',
      tenantId: json['tenant_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 30,
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class OperatingHourModel extends OperatingHourEntity {
  const OperatingHourModel({
    required super.id,
    required super.tenantId,
    required super.dayOfWeek,
    required super.openTime,
    required super.closeTime,
    required super.cutoffTime,
    required super.isClosed,
  });

  factory OperatingHourModel.fromJson(Map<String, dynamic> json) {
    String cleanTime(dynamic raw) {
      final s = raw?.toString() ?? '08:00';
      return s.length >= 5 ? s.substring(0, 5) : s;
    }

    return OperatingHourModel(
      id: json['id']?.toString() ?? '',
      tenantId: json['tenant_id']?.toString() ?? '',
      dayOfWeek: (json['day_of_week'] as num?)?.toInt() ?? 1,
      openTime: cleanTime(json['open_time']),
      closeTime: cleanTime(json['close_time']),
      cutoffTime: cleanTime(json['cutoff_time']),
      isClosed: json['is_closed'] as bool? ?? false,
    );
  }
}

class TenantModel extends TenantEntity {
  const TenantModel({
    required super.id,
    required super.name,
    required super.slug,
    required super.businessType,
    super.logoUrl,
    super.phone,
    super.address,
    super.isActive,
    super.services,
    super.operatingHours,
    super.subscriptionStatus,
    super.subscriptionPlanName,
    super.subscriptionEndsAt,
    super.maxMonthlyQueues,
    super.usedMonthlyQueues,
  });

  factory TenantModel.fromJson(
    Map<String, dynamic> json, {
    List<ServiceEntity> services = const [],
    List<OperatingHourEntity> operatingHours = const [],
    String? subscriptionStatus,
    String? subscriptionPlanName,
    DateTime? subscriptionEndsAt,
    int? maxMonthlyQueues,
    int usedMonthlyQueues = 0,
  }) {
    return TenantModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      businessType: json['business_type']?.toString() ?? 'Umum',
      logoUrl: json['logo_url']?.toString(),
      phone: json['phone']?.toString(),
      address: json['address']?.toString(),
      isActive: json['is_active'] as bool? ?? true,
      services: services,
      operatingHours: operatingHours,
      subscriptionStatus: subscriptionStatus,
      subscriptionPlanName: subscriptionPlanName,
      subscriptionEndsAt: subscriptionEndsAt,
      maxMonthlyQueues: maxMonthlyQueues,
      usedMonthlyQueues: usedMonthlyQueues,
    );
  }
}
