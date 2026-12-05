import 'package:image_picker/image_picker.dart';
import '../../domain/entities/subscription_entity.dart';
import '../../domain/entities/subscription_plan_entity.dart';
import '../../domain/repositories/subscription_repository.dart';
import '../datasources/subscription_remote_data_source.dart';

class SubscriptionRepositoryImpl implements SubscriptionRepository {
  final SubscriptionRemoteDataSource remoteDataSource;

  SubscriptionRepositoryImpl(this.remoteDataSource);

  @override
  Future<List<SubscriptionPlanEntity>> getSubscriptionPlans() {
    return remoteDataSource.getSubscriptionPlans();
  }

  @override
  Future<String> uploadPaymentProofFile({required XFile file, required String tenantId}) {
    return remoteDataSource.uploadPaymentProofFile(file: file, tenantId: tenantId);
  }

  @override
  Future<void> submitPaymentProof({
    required String tenantId,
    required String planId,
    required String paymentProofUrl,
  }) {
    return remoteDataSource.submitPaymentProof(
      tenantId: tenantId,
      planId: planId,
      paymentProofUrl: paymentProofUrl,
    );
  }

  @override
  Stream<SubscriptionEntity?> streamSubscription(String tenantId) {
    return remoteDataSource.streamSubscription(tenantId);
  }

  @override
  Future<void> incrementQueueUsage(String tenantId) {
    return remoteDataSource.incrementQueueUsage(tenantId);
  }

  @override
  Future<void> setTrialForNewTenant(String tenantId) {
    return remoteDataSource.setTrialForNewTenant(tenantId);
  }

  @override
  Future<void> requestUpgrade({
    required String tenantId,
    required String plan,
    required String paymentProofUrl,
  }) {
    return remoteDataSource.requestUpgrade(
      tenantId: tenantId,
      plan: plan,
      paymentProofUrl: paymentProofUrl,
    );
  }

  @override
  Future<void> approveSubscription(String tenantId) {
    return remoteDataSource.approveSubscription(tenantId);
  }

  @override
  Future<void> rejectSubscription(String tenantId) {
    return remoteDataSource.rejectSubscription(tenantId);
  }
}
