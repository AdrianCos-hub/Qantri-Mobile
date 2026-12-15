import '../../domain/entities/subscription_plan_entity.dart';

class SubscriptionPlanModel extends SubscriptionPlanEntity {
  const SubscriptionPlanModel({
    required super.id,
    required super.name,
    required super.price,
    required super.maxMonthlyQueues,
    required super.maxDevices,
    required super.hasPrinterSupport,
    required super.hasWaGateway,
    super.description,
  });

  factory SubscriptionPlanModel.fromJson(Map<String, dynamic> json) {
    return SubscriptionPlanModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      maxMonthlyQueues: (json['max_monthly_queues'] as num?)?.toInt() ?? 300,
      maxDevices: (json['max_devices'] as num?)?.toInt() ?? 1,
      hasPrinterSupport: json['has_printer_support'] as bool? ?? false,
      hasWaGateway: json['has_wa_gateway'] as bool? ?? false,
      description: json['description']?.toString(),
    );
  }
}
