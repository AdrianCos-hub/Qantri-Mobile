class AdminOperatingHourEntity {
  final String id;
  final String tenantId;
  final int dayOfWeek;
  final String openTime;
  final String closeTime;
  final String cutoffTime;
  final bool isClosed;

  const AdminOperatingHourEntity({
    required this.id,
    required this.tenantId,
    required this.dayOfWeek,
    required this.openTime,
    required this.closeTime,
    required this.cutoffTime,
    required this.isClosed,
  });

  factory AdminOperatingHourEntity.fromJson(Map<String, dynamic> json) {
    String clean(dynamic raw) {
      final s = raw?.toString() ?? '08:00';
      return s.length >= 5 ? s.substring(0, 5) : s;
    }

    return AdminOperatingHourEntity(
      id: json['id']?.toString() ?? '',
      tenantId: json['tenant_id']?.toString() ?? '',
      dayOfWeek: (json['day_of_week'] as num?)?.toInt() ?? 1,
      openTime: clean(json['open_time']),
      closeTime: clean(json['close_time']),
      cutoffTime: clean(json['cutoff_time']),
      isClosed: json['is_closed'] as bool? ?? false,
    );
  }
}

class AdminStoreSettingsEntity {
  final String id;
  final String name;
  final String slug;
  final String businessType;
  final String? phone;
  final String? address;
  final bool isActive;
  final List<AdminOperatingHourEntity> operatingHours;

  const AdminStoreSettingsEntity({
    required this.id,
    required this.name,
    required this.slug,
    required this.businessType,
    this.phone,
    this.address,
    this.isActive = true,
    this.operatingHours = const [],
  });
}
