import 'dart:typed_data';
import '../../domain/entities/pending_subscription_entity.dart';
import '../datasources/super_admin_remote_data_source.dart';

class SuperAdminRepositoryImpl {
  final SuperAdminRemoteDataSource _dataSource;

  SuperAdminRepositoryImpl({SuperAdminRemoteDataSource? dataSource})
      : _dataSource = dataSource ?? SuperAdminRemoteDataSource();

  Future<SuperAdminDashboardBundle> getDashboardBundle() =>
      _dataSource.getDashboardBundle();

  Future<void> approveSubscription(String subscriptionId) =>
      _dataSource.approveSubscription(subscriptionId);

  Future<void> rejectSubscription({
    required String subscriptionId,
    required String reason,
  }) =>
      _dataSource.rejectSubscription(
        subscriptionId: subscriptionId,
        reason: reason,
      );

  Future<void> extendSubscription30Days({
    required String tenantId,
    String? subscriptionId,
    DateTime? currentEndsAt,
  }) =>
      _dataSource.extendSubscription30Days(
        tenantId: tenantId,
        subscriptionId: subscriptionId,
        currentEndsAt: currentEndsAt,
      );

  Future<void> toggleTenantActive({
    required String tenantId,
    required bool isActive,
  }) =>
      _dataSource.toggleTenantActive(
        tenantId: tenantId,
        isActive: isActive,
      );

  Future<void> updateSubscriptionPlan({
    required String planId,
    required double price,
    required int maxMonthlyQueues,
  }) =>
      _dataSource.updateSubscriptionPlan(
        planId: planId,
        price: price,
        maxMonthlyQueues: maxMonthlyQueues,
      );

  Future<String> uploadOfficialQrisImage({
    required Uint8List imageBytes,
    required String fileName,
  }) =>
      _dataSource.uploadOfficialQrisImage(
        imageBytes: imageBytes,
        fileName: fileName,
      );
}
