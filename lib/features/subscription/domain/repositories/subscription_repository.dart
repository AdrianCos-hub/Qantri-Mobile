import 'package:image_picker/image_picker.dart';
import '../entities/subscription_entity.dart';
import '../entities/subscription_plan_entity.dart';

abstract class SubscriptionRepository {
  Future<List<SubscriptionPlanEntity>> getSubscriptionPlans();
  Future<String> uploadPaymentProofFile({required XFile file, required String tenantId});
  Future<void> submitPaymentProof({
    required String tenantId,
    required String planId,
    required String paymentProofUrl,
  });
  Stream<SubscriptionEntity?> streamSubscription(String tenantId);
  Future<void> incrementQueueUsage(String tenantId);
  Future<void> setTrialForNewTenant(String tenantId);
  Future<void> requestUpgrade({
    required String tenantId,
    required String plan,
    required String paymentProofUrl,
  });
  Future<void> approveSubscription(String tenantId);
  Future<void> rejectSubscription(String tenantId);
}
