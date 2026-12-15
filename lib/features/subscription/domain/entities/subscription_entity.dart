class SubscriptionEntity {
  final String id;
  final String tenantId;
  final String planId;
  final String planName;
  final double planPrice;
  final int maxMonthlyQueues;
  final int maxDevices;
  final bool hasPrinterSupport;
  final bool hasWaGateway;
  final String status;
  final DateTime startsAt;
  final DateTime endsAt;
  final DateTime? quotaResetAt;
  final String? paymentProofUrl;
  final String? rejectionReason;
  final String? notes;
  final int usedMonthlyQueues;

  const SubscriptionEntity({
    required this.id,
    required this.tenantId,
    required this.planId,
    required this.planName,
    required this.planPrice,
    required this.maxMonthlyQueues,
    required this.maxDevices,
    required this.hasPrinterSupport,
    required this.hasWaGateway,
    required this.status,
    required this.startsAt,
    required this.endsAt,
    this.quotaResetAt,
    this.paymentProofUrl,
    this.rejectionReason,
    this.notes,
    this.usedMonthlyQueues = 0,
  });

  bool get isActive =>
      (status == 'active' || status == 'trial') &&
      endsAt.isAfter(DateTime.now());

  bool get isPendingVerification =>
      status == 'pending_verification' || status == 'pending_approval';

  bool get isRejected => status == 'rejected';

  String? get effectiveRejectionReason =>
      (rejectionReason != null && rejectionReason!.isNotEmpty)
          ? rejectionReason
          : notes;
}
