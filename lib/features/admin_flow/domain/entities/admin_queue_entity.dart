class AdminQueueEntity {
  final String id;
  final String tenantId;
  final String? customerId;
  final String? serviceId;
  final String? serviceName;
  final String servicePrefix;
  final String customerName;
  final String customerPhone;
  final int queueNumber;
  final String queueDate;
  final String type;
  final String status;
  final int recallCount;
  final DateTime? calledAt;
  final DateTime? servingAt;
  final DateTime? skippedAt;
  final DateTime? completedAt;
  final DateTime createdAt;

  const AdminQueueEntity({
    required this.id,
    required this.tenantId,
    this.customerId,
    this.serviceId,
    this.serviceName,
    this.servicePrefix = 'A',
    required this.customerName,
    required this.customerPhone,
    required this.queueNumber,
    required this.queueDate,
    required this.type,
    required this.status,
    required this.recallCount,
    this.calledAt,
    this.servingAt,
    this.skippedAt,
    this.completedAt,
    required this.createdAt,
  });

  bool get isCalled => status == 'called' || status == 'calling';

  bool get isCalledOrServing => isCalled || status == 'serving';

  bool get canRecall =>
      (status == 'skipped' || isCalled) && recallCount < 1;

  Duration? get skippedRemainingTolerance {
    if (status != 'skipped') return null;
    final base = skippedAt ?? calledAt ?? createdAt;
    final deadline = base.toUtc().add(const Duration(minutes: 5));
    final diff = deadline.difference(DateTime.now().toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  bool get isSkippedExpired {
    final rem = skippedRemainingTolerance;
    return rem != null && rem <= Duration.zero;
  }
}
