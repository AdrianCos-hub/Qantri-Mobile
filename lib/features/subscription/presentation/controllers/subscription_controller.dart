import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../super_admin/domain/entities/pending_subscription_entity.dart';
import '../../data/repositories/subscription_repository_impl.dart';
import '../../domain/entities/subscription_entity.dart';
import '../../domain/entities/subscription_plan_entity.dart';
import '../../domain/repositories/subscription_repository.dart';

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>((ref) {
  return SubscriptionRepositoryImpl();
});

final subscriptionPlansProvider =
    FutureProvider<List<SubscriptionPlanEntity>>((ref) {
  return ref.watch(subscriptionRepositoryProvider).getSubscriptionPlans();
});

final platformSettingsProvider =
    FutureProvider.autoDispose<PlatformSettingsEntity>((ref) {
  return ref.watch(subscriptionRepositoryProvider).getPlatformSettings();
});

final tenantSubscriptionProvider =
    FutureProvider.family<SubscriptionEntity?, String>((ref, tenantId) {
  return ref
      .watch(subscriptionRepositoryProvider)
      .getTenantSubscription(tenantId);
});

final tenantSubscriptionHistoryProvider =
    FutureProvider.family<List<SubscriptionEntity>, String>((ref, tenantId) {
  return ref
      .watch(subscriptionRepositoryProvider)
      .getSubscriptionHistory(tenantId);
});
