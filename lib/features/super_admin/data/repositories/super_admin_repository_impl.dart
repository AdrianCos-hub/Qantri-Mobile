import '../../domain/entities/pending_subscription_entity.dart';
import '../datasources/super_admin_remote_data_source.dart';

abstract class SuperAdminRepository {
  Future<List<PendingSubscriptionEntity>> getSubscriptions({String? statusFilter});
  Stream<List<PendingSubscriptionEntity>> streamSubscriptions();
  Future<void> approveSubscription({required String subscriptionId, required String tenantId});
  Future<void> rejectSubscription({required String subscriptionId, required String tenantId, String? reason});
}

class SuperAdminRepositoryImpl implements SuperAdminRepository {
  final SuperAdminRemoteDataSource remoteDataSource;

  SuperAdminRepositoryImpl(this.remoteDataSource);

  @override
  Future<List<PendingSubscriptionEntity>> getSubscriptions({String? statusFilter}) {
    return remoteDataSource.getSubscriptions(statusFilter: statusFilter);
  }

  @override
  Stream<List<PendingSubscriptionEntity>> streamSubscriptions() {
    return remoteDataSource.streamSubscriptions();
  }

  @override
  Future<void> approveSubscription({required String subscriptionId, required String tenantId}) {
    return remoteDataSource.approveSubscription(subscriptionId: subscriptionId, tenantId: tenantId);
  }

  @override
  Future<void> rejectSubscription({required String subscriptionId, required String tenantId, String? reason}) {
    return remoteDataSource.rejectSubscription(
      subscriptionId: subscriptionId,
      tenantId: tenantId,
      reason: reason,
    );
  }
}

