import 'dart:typed_data';
import '../../../super_admin/domain/entities/pending_subscription_entity.dart';
import '../entities/subscription_entity.dart';
import '../entities/subscription_plan_entity.dart';

abstract class SubscriptionRepository {
  Future<List<SubscriptionPlanEntity>> getSubscriptionPlans();
  Future<SubscriptionEntity?> getTenantSubscription(String tenantId);
  Future<List<SubscriptionEntity>> getSubscriptionHistory(String tenantId);
  Future<PlatformSettingsEntity> getPlatformSettings();
  Future<void> submitPaymentProof({
    required String tenantId,
    required String planId,
    required Uint8List imageBytes,
    required String fileName,
  });
}
