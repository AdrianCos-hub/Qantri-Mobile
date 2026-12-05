class AdminOperatingHour {
  final int dayOfWeek; // 1 = Senin .. 7 = Minggu
  final String openTime; // HH:mm
  final String closeTime; // HH:mm
  final String cutoffTime; // HH:mm
  final bool isClosed;

  const AdminOperatingHour({
    required this.dayOfWeek,
    required this.openTime,
    required this.closeTime,
    required this.cutoffTime,
    required this.isClosed,
  });

  String get dayName {
    const names = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    if (dayOfWeek >= 1 && dayOfWeek <= 7) {
      return names[dayOfWeek - 1];
    }
    return 'Hari $dayOfWeek';
  }

  AdminOperatingHour copyWith({
    int? dayOfWeek,
    String? openTime,
    String? closeTime,
    String? cutoffTime,
    bool? isClosed,
  }) {
    return AdminOperatingHour(
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      openTime: openTime ?? this.openTime,
      closeTime: closeTime ?? this.closeTime,
      cutoffTime: cutoffTime ?? this.cutoffTime,
      isClosed: isClosed ?? this.isClosed,
    );
  }

  factory AdminOperatingHour.fromJson(Map<String, dynamic> json) {
    String fmt(dynamic v, String fallback) {
      final s = (v ?? fallback).toString();
      return s.length >= 5 ? s.substring(0, 5) : s;
    }

    return AdminOperatingHour(
      dayOfWeek: json['day_of_week'] as int? ?? 1,
      openTime: fmt(json['open_time'], '08:00'),
      closeTime: fmt(json['close_time'], '21:00'),
      cutoffTime: fmt(json['cutoff_time'], '20:30'),
      isClosed: json['is_closed'] as bool? ?? false,
    );
  }
}

class AdminStoreSettingsEntity {
  final String tenantId;
  final String name;
  final String slug;
  final String businessType;
  final String? phone;
  final String? address;
  final List<AdminOperatingHour> operatingHours;

  const AdminStoreSettingsEntity({
    required this.tenantId,
    required this.name,
    required this.slug,
    required this.businessType,
    this.phone,
    this.address,
    required this.operatingHours,
  });

  AdminStoreSettingsEntity copyWith({
    String? name,
    String? slug,
    String? businessType,
    String? phone,
    String? address,
    List<AdminOperatingHour>? operatingHours,
  }) {
    return AdminStoreSettingsEntity(
      tenantId: tenantId,
      name: name ?? this.name,
      slug: slug ?? this.slug,
      businessType: businessType ?? this.businessType,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      operatingHours: operatingHours ?? this.operatingHours,
    );
  }

  String get deepLinkUrl => 'https://qantri.app/toko/$slug';
  String get shortDeepLink => 'qantri.app/toko/$slug';
}
