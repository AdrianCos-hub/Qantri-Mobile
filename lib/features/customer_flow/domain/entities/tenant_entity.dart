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

class OperatingHourEntity {
  final String id;
  final String tenantId;
  final int dayOfWeek;
  final String openTime;
  final String closeTime;
  final String cutoffTime;
  final bool isClosed;

  const OperatingHourEntity({
    required this.id,
    required this.tenantId,
    required this.dayOfWeek,
    required this.openTime,
    required this.closeTime,
    required this.cutoffTime,
    required this.isClosed,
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
  final List<ServiceEntity> services;
  final List<OperatingHourEntity> operatingHours;
  final String? subscriptionStatus;
  final String? subscriptionPlanName;
  final DateTime? subscriptionEndsAt;
  final int? maxMonthlyQueues;
  final int usedMonthlyQueues;

  const TenantEntity({
    required this.id,
    required this.name,
    required this.slug,
    required this.businessType,
    this.logoUrl,
    this.phone,
    this.address,
    this.isActive = true,
    this.services = const [],
    this.operatingHours = const [],
    this.subscriptionStatus,
    this.subscriptionPlanName,
    this.subscriptionEndsAt,
    this.maxMonthlyQueues,
    this.usedMonthlyQueues = 0,
  });

  bool get hasActiveSubscription {
    if (subscriptionStatus == null || subscriptionEndsAt == null) return true;
    final activeStatus = subscriptionStatus == 'active' ||
        subscriptionStatus == 'trial';
    return activeStatus && subscriptionEndsAt!.isAfter(DateTime.now());
  }

  bool get hasMonthlyQuotaRemaining {
    if (maxMonthlyQueues == null || maxMonthlyQueues! <= 0) return true;
    return usedMonthlyQueues < maxMonthlyQueues!;
  }

  bool get canBookFutureSchedule {
    final p = (subscriptionPlanName ?? '').toLowerCase();
    return hasActiveSubscription &&
        (p.contains('standard') || p.contains('premium'));
  }

  OperatingHourEntity? get todayOperatingHour {
    final today = DateTime.now().weekday;
    for (final h in operatingHours) {
      if (h.dayOfWeek == today) return h;
    }
    return null;
  }
}
