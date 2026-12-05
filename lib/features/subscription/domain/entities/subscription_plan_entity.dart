class SubscriptionPlanEntity {
  final String id;
  final String name; // 'Basic', 'Standard', 'Premium'
  final double price;
  final int maxMonthlyQueues;
  final int maxDevices;
  final bool hasPrinterSupport;
  final bool hasWaGateway;
  final String? description;

  const SubscriptionPlanEntity({
    required this.id,
    required this.name,
    required this.price,
    required this.maxMonthlyQueues,
    required this.maxDevices,
    required this.hasPrinterSupport,
    required this.hasWaGateway,
    this.description,
  });

  bool get isUnlimitedQueues =>
      maxMonthlyQueues < 0 || maxMonthlyQueues >= 99999;
}
