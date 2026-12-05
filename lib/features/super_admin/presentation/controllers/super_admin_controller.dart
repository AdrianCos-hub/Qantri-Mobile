import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/supabase_client.dart';
import '../../data/datasources/super_admin_remote_data_source.dart';
import '../../data/repositories/super_admin_repository_impl.dart';
import '../../domain/entities/pending_subscription_entity.dart';

/// StateProvider untuk bypass simulasi mode preview Super Admin tanpa login ulang
final superAdminDemoModeProvider = StateProvider<bool>((ref) => false);

final superAdminRemoteDataSourceProvider = Provider<SuperAdminRemoteDataSource>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return SuperAdminRemoteDataSourceImpl(supabase);
});

final superAdminRepositoryProvider = Provider<SuperAdminRepository>((ref) {
  final ds = ref.watch(superAdminRemoteDataSourceProvider);
  return SuperAdminRepositoryImpl(ds);
});

final superAdminSubscriptionsProvider =
    FutureProvider.family<List<PendingSubscriptionEntity>, String?>((ref, statusFilter) async {
  final repo = ref.watch(superAdminRepositoryProvider);
  return await repo.getSubscriptions(statusFilter: statusFilter);
});

class SuperAdminActionNotifier extends StateNotifier<AsyncValue<void>> {
  final SuperAdminRepository _repository;
  final Ref _ref;

  SuperAdminActionNotifier(this._repository, this._ref) : super(const AsyncValue.data(null));

  Future<void> approve({required String subscriptionId, required String tenantId}) async {
    state = const AsyncValue.loading();
    try {
      await _repository.approveSubscription(
        subscriptionId: subscriptionId,
        tenantId: tenantId,
      );
      state = const AsyncValue.data(null);
      _ref.invalidate(superAdminSubscriptionsProvider);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> reject({
    required String subscriptionId,
    required String tenantId,
    String? reason,
  }) async {
    state = const AsyncValue.loading();
    try {
      await _repository.rejectSubscription(
        subscriptionId: subscriptionId,
        tenantId: tenantId,
        reason: reason,
      );
      state = const AsyncValue.data(null);
      _ref.invalidate(superAdminSubscriptionsProvider);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final superAdminActionProvider =
    StateNotifierProvider<SuperAdminActionNotifier, AsyncValue<void>>((ref) {
  final repo = ref.watch(superAdminRepositoryProvider);
  return SuperAdminActionNotifier(repo, ref);
});

