import '../../domain/entities/tenant_entity.dart';

class OperatingHourModel extends OperatingHourEntity {
  const OperatingHourModel({
    required super.dayOfWeek,
    required super.openTime,
    required super.closeTime,
    required super.cutoffTime,
    required super.isClosed,
  });

  factory OperatingHourModel.fromJson(Map<String, dynamic> json) {
    return OperatingHourModel(
      dayOfWeek: json['day_of_week'] as int,
      openTime: json['open_time'] as String,
      closeTime: json['close_time'] as String,
      cutoffTime: json['cutoff_time'] as String,
      isClosed: json['is_closed'] as bool? ?? false,
    );
  }
}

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
      id: json['id'] as String,
      tenantId: json['tenant_id'] as String,
      name: json['name'] as String,
      durationMinutes: json['duration_minutes'] as int? ?? 30,
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      isActive: json['is_active'] as bool? ?? true,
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
    required super.isActive,
    super.operatingHours,
    super.services,
  });

  factory TenantModel.fromJson(Map<String, dynamic> json) {
    var hours = <OperatingHourEntity>[];
    if (json['operating_hours'] != null) {
      hours = (json['operating_hours'] as List)
          .map((h) => OperatingHourModel.fromJson(h as Map<String, dynamic>))
          .toList();
    }

    var serviceList = <ServiceEntity>[];
    if (json['services'] != null) {
      serviceList = (json['services'] as List)
          .map((s) => ServiceModel.fromJson(s as Map<String, dynamic>))
          .toList();
    }

    return TenantModel(
      id: json['id'] as String,
      name: json['name'] as String,
      slug: json['slug'] as String,
      businessType: json['business_type'] as String,
      logoUrl: json['logo_url'] as String?,
      phone: json['phone'] as String?,
      address: json['address'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      operatingHours: hours,
      services: serviceList,
    );
  }
}

