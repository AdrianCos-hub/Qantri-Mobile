import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/network/supabase_client.dart';
import '../../data/datasources/subscription_remote_data_source.dart';
import '../../data/repositories/subscription_repository_impl.dart';
import '../../domain/entities/subscription_entity.dart';
import '../../domain/entities/subscription_plan_entity.dart';
import '../../domain/repositories/subscription_repository.dart';

final subscriptionDataSourceProvider = Provider<SubscriptionRemoteDataSource>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return SubscriptionRemoteDataSourceImpl(supabase);
});

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>((ref) {
  final ds = ref.watch(subscriptionDataSourceProvider);
  return SubscriptionRepositoryImpl(ds);
});

final subscriptionPlansProvider =
    FutureProvider<List<SubscriptionPlanEntity>>((ref) async {
  final repo = ref.watch(subscriptionRepositoryProvider);
  return await repo.getSubscriptionPlans();
});

final tenantSubscriptionStreamProvider =
    StreamProvider.family.autoDispose<SubscriptionEntity?, String>((ref, tenantId) {
  final repo = ref.watch(subscriptionRepositoryProvider);
  return repo.streamSubscription(tenantId);
});

class SubscriptionGatekeeper {
  final SubscriptionEntity? subscription;

  const SubscriptionGatekeeper(this.subscription);

  bool get isActive {
    if (subscription == null) return false;
    final status = subscription!.status.toLowerCase();
    if (status == 'expired' || status == 'pending_approval') return false;
    if (status == 'trial' && subscription!.endsAt.isBefore(DateTime.now())) return false;
    if (status == 'active' && subscription!.endsAt.isBefore(DateTime.now())) return false;
    return true;
  }

  int get maxMonthlyQueues {
    final plan = (subscription?.plan ?? 'basic').toLowerCase();
    if (plan.contains('premium')) return 9999999;
    if (plan.contains('standard')) return 1500;
    return 300; // basic
  }

  int get maxDevices {
    final plan = (subscription?.plan ?? 'basic').toLowerCase();
    if (plan.contains('premium')) return 9999999;
    if (plan.contains('standard')) return 3;
    return 1; // basic
  }

  bool get canTakeQueue {
    if (!isActive) return false;
    final used = subscription?.usedQueueCount ?? 0;
    return used < maxMonthlyQueues;
  }

  bool get canBookFutureSchedule {
    if (!isActive) return false;
    final plan = (subscription?.plan ?? 'basic').toLowerCase();
    return plan.contains('standard') || plan.contains('premium');
  }

  bool get canUseMultiOutlet {
    if (!isActive) return false;
    final plan = (subscription?.plan ?? 'basic').toLowerCase();
    return plan.contains('premium');
  }

  static void showUpgradeDialog(BuildContext context, String tenantId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batas Kuota Langganan Tercapai'),
        content: const Text(
          'Kuota antrean bulanan Anda telah habis atau masa aktif paket telah berakhir. '
          'Tingkatkan ke Paket Standard atau Premium untuk melanjutkan operasional antrean.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Nanti Saja'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.push('/subscription/upgrade/$tenantId');
            },
            child: const Text('Upgrade Sekarang'),
          ),
        ],
      ),
    );
  }
}

final subscriptionGatekeeperProvider =
    Provider.family<SubscriptionGatekeeper, String>((ref, tenantId) {
  final subAsync = ref.watch(tenantSubscriptionStreamProvider(tenantId));
  return SubscriptionGatekeeper(subAsync.asData?.value);
});

class SubscriptionPaymentNotifier extends StateNotifier<AsyncValue<void>> {
  final SubscriptionRepository _repo;

  SubscriptionPaymentNotifier(this._repo) : super(const AsyncValue.data(null));

  Future<void> submitProof({
    required String tenantId,
    required String planId,
    String? proofUrl,
    XFile? proofFile,
  }) async {
    state = const AsyncValue.loading();
    try {
      String finalUrl = proofUrl ?? '';
      if (proofFile != null) {
        finalUrl = await _repo.uploadPaymentProofFile(
          file: proofFile,
          tenantId: tenantId,
        );
      }
      if (finalUrl.isEmpty) {
        finalUrl = 'demo://qris-proof-${DateTime.now().millisecondsSinceEpoch}';
      }
      await _repo.submitPaymentProof(
        tenantId: tenantId,
        planId: planId,
        paymentProofUrl: finalUrl,
      );
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final subscriptionPaymentProvider =
    StateNotifierProvider<SubscriptionPaymentNotifier, AsyncValue<void>>((ref) {
  final repo = ref.watch(subscriptionRepositoryProvider);
  return SubscriptionPaymentNotifier(repo);
});
