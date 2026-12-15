import 'dart:typed_data';
import '../../../super_admin/domain/entities/pending_subscription_entity.dart';
import '../../domain/entities/subscription_entity.dart';
import '../../domain/entities/subscription_plan_entity.dart';
import '../../domain/repositories/subscription_repository.dart';
import '../datasources/subscription_remote_data_source.dart';

class SubscriptionRepositoryImpl implements SubscriptionRepository {
  final SubscriptionRemoteDataSource _dataSource;

  SubscriptionRepositoryImpl({SubscriptionRemoteDataSource? dataSource})
      : _dataSource = dataSource ?? SubscriptionRemoteDataSource();

  @override
  Future<List<SubscriptionPlanEntity>> getSubscriptionPlans() =>
      _dataSource.getSubscriptionPlans();

  @override
  Future<SubscriptionEntity?> getTenantSubscription(String tenantId) =>
      _dataSource.getTenantSubscription(tenantId);

  @override
  Future<List<SubscriptionEntity>> getSubscriptionHistory(String tenantId) =>
      _dataSource.getSubscriptionHistory(tenantId);

  @override
  Future<PlatformSettingsEntity> getPlatformSettings() =>
      _dataSource.getPlatformSettings();

  @override
  Future<void> submitPaymentProof({
    required String tenantId,
    required String planId,
    required Uint8List imageBytes,
    required String fileName,
  }) =>
      _dataSource.submitPaymentProof(
        tenantId: tenantId,
        planId: planId,
        imageBytes: imageBytes,
        fileName: fileName,
      );
}
