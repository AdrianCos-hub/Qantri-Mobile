class OperatingHourEntity {
  final int dayOfWeek; // 1 = Monday, 7 = Sunday
  final String openTime;
  final String closeTime;
  final String cutoffTime;
  final bool isClosed;

  const OperatingHourEntity({
    required this.dayOfWeek,
    required this.openTime,
    required this.closeTime,
    required this.cutoffTime,
    required this.isClosed,
  });

  /// Cek apakah saat ini toko sedang buka dan belum melewati waktu cutoff antrean live
  bool isLiveQueueOpenNow() {
    if (isClosed) return false;
    final now = DateTime.now();
    // Parse HH:mm:ss
    final openParts = openTime.split(':').map(int.parse).toList();
    final cutoffParts = cutoffTime.split(':').map(int.parse).toList();

    final openDateTime = DateTime(now.year, now.month, now.day, openParts[0], openParts[1]);
    final cutoffDateTime = DateTime(now.year, now.month, now.day, cutoffParts[0], cutoffParts[1]);

    return now.isAfter(openDateTime) && now.isBefore(cutoffDateTime);
  }
}

class ServiceEntity {
  final String id;
  final String tenantId;
  final String name;
  final int durationMinutes;
  final double price;
  final bool isActive;

  const ServiceEntity({
    required this.id,
    required this.tenantId,
    required this.name,
    required this.durationMinutes,
    required this.price,
    required this.isActive,
  });
}

class TenantEntity {
  final String id;
  final String name;
  final String slug;
  final String businessType;
  final String? logoUrl;
  final String? phone;
  final String? address;
  final bool isActive;
  final List<OperatingHourEntity> operatingHours;
  final List<ServiceEntity> services;

  const TenantEntity({
    required this.id,
    required this.name,
    required this.slug,
    required this.businessType,
    this.logoUrl,
    this.phone,
    this.address,
    required this.isActive,
    this.operatingHours = const [],
    this.services = const [],
  });

  /// Cek jam operasional hari ini (1 = Senin, 7 = Minggu)
  OperatingHourEntity? get todayOperatingHour {
    final currentDay = DateTime.now().weekday;
    try {
      return operatingHours.firstWhere((h) => h.dayOfWeek == currentDay);
    } catch (_) {
      return null;
    }
  }

  bool get isOpenForLiveQueue {
    final todayHour = todayOperatingHour;
    if (todayHour == null) return false;
    return todayHour.isLiveQueueOpenNow();
  }
}

