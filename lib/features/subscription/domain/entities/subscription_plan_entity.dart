class SubscriptionPlanEntity {
  final String id;
  final String name;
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

  bool get isUnlimited => maxMonthlyQueues <= 0;
}
