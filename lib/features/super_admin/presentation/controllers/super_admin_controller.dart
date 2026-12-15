import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../data/repositories/super_admin_repository_impl.dart';
import '../../domain/entities/pending_subscription_entity.dart';

final superAdminRepositoryProvider = Provider<SuperAdminRepositoryImpl>((ref) {
  return SuperAdminRepositoryImpl();
});

final superAdminDashboardProvider =
    FutureProvider.autoDispose<SuperAdminDashboardBundle>((ref) async {
  final client = SupabaseService.instance.client;
  final channel = client.channel('superadmin-live-sync');

  channel
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'tenant_subscriptions',
        callback: (_) => ref.invalidateSelf(),
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'tenants',
        callback: (_) => ref.invalidateSelf(),
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'subscription_plans',
        callback: (_) => ref.invalidateSelf(),
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'platform_settings',
        callback: (_) => ref.invalidateSelf(),
      )
      .subscribe();

  ref.onDispose(() {
    client.removeChannel(channel);
  });

  return ref.watch(superAdminRepositoryProvider).getDashboardBundle();
});

final superAdminActionControllerProvider =
    StateNotifierProvider<SuperAdminActionController, bool>((ref) {
  return SuperAdminActionController(ref);
});

class SuperAdminActionController extends StateNotifier<bool> {
  final Ref _ref;

  SuperAdminActionController(this._ref) : super(false);

  SuperAdminRepositoryImpl get _repo =>
      _ref.read(superAdminRepositoryProvider);

  Future<void> approveSubscription(String subscriptionId) async {
    state = true;
    try {
      await _repo.approveSubscription(subscriptionId);
      _ref.invalidate(superAdminDashboardProvider);
    } finally {
      state = false;
    }
  }

  Future<void> rejectSubscription({
    required String subscriptionId,
    required String reason,
  }) async {
    state = true;
    try {
      await _repo.rejectSubscription(
        subscriptionId: subscriptionId,
        reason: reason,
      );
      _ref.invalidate(superAdminDashboardProvider);
    } finally {
      state = false;
    }
  }

  Future<void> extendSubscription30Days({
    required String tenantId,
    String? subscriptionId,
    DateTime? currentEndsAt,
  }) async {
    state = true;
    try {
      await _repo.extendSubscription30Days(
        tenantId: tenantId,
        subscriptionId: subscriptionId,
        currentEndsAt: currentEndsAt,
      );
      _ref.invalidate(superAdminDashboardProvider);
    } finally {
      state = false;
    }
  }

  Future<void> toggleTenantActive({
    required String tenantId,
    required bool isActive,
  }) async {
    state = true;
    try {
      await _repo.toggleTenantActive(tenantId: tenantId, isActive: isActive);
      _ref.invalidate(superAdminDashboardProvider);
    } finally {
      state = false;
    }
  }

  Future<void> updateSubscriptionPlan({
    required String planId,
    required double price,
    required int maxMonthlyQueues,
  }) async {
    state = true;
    try {
      await _repo.updateSubscriptionPlan(
        planId: planId,
        price: price,
        maxMonthlyQueues: maxMonthlyQueues,
      );
      _ref.invalidate(superAdminDashboardProvider);
    } finally {
      state = false;
    }
  }

  Future<String> uploadOfficialQrisImage({
    required Uint8List imageBytes,
    required String fileName,
  }) async {
    state = true;
    try {
      final url = await _repo.uploadOfficialQrisImage(
        imageBytes: imageBytes,
        fileName: fileName,
      );
      _ref.invalidate(superAdminDashboardProvider);
      return url;
    } finally {
      state = false;
    }
  }
}
