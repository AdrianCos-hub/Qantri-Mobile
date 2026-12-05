import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/supabase_client.dart';
import '../../../subscription/presentation/controllers/subscription_controller.dart';
import '../../data/datasources/admin_merchant_data_source.dart';
import '../../data/datasources/admin_queue_data_source.dart';
import '../../data/repositories/admin_queue_repository_impl.dart';
import '../../domain/entities/admin_queue_entity.dart';
import '../../domain/entities/admin_service_entity.dart';
import '../../domain/entities/admin_store_settings_entity.dart';
import '../../domain/repositories/admin_queue_repository.dart';

final adminQueueDataSourceProvider = Provider<AdminQueueDataSource>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return AdminQueueDataSourceImpl(supabase);
});

final adminQueueRepositoryProvider = Provider<AdminQueueRepository>((ref) {
  final ds = ref.watch(adminQueueDataSourceProvider);
  return AdminQueueRepositoryImpl(ds);
});

final adminMerchantDataSourceProvider = Provider<AdminMerchantDataSource>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return AdminMerchantDataSource(supabase);
});

final adminTodayQueuesStreamProvider =
    StreamProvider.family<List<AdminQueueEntity>, String>((ref, tenantId) {
  final repo = ref.watch(adminQueueRepositoryProvider);
  return repo.streamTodayQueues(tenantId);
});

// =============================================================================
// CONTROLLER UTAMA ANTREAN POS (TAB 1)
// =============================================================================
class AdminDashboardController extends StateNotifier<AsyncValue<void>> {
  final AdminQueueRepository _repository;
  final Ref _ref;

  AdminDashboardController(this._repository, this._ref)
      : super(const AsyncValue.data(null));

  Future<void> callQueue(String queueId) async {
    state = const AsyncValue.loading();
    try {
      await _repository.callQueue(queueId);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Panggil Antrean Berikutnya (1-Touch Hero Action)
  /// - Jika ada antrean berstatus `calling`/`serving`, selesaikan terlebih dahulu (opsional) atau langsung panggil antrean `waiting` berikutnya.
  Future<AdminQueueEntity?> callNextQueue({
    required List<AdminQueueEntity> allQueues,
    AdminQueueEntity? currentActive,
  }) async {
    state = const AsyncValue.loading();
    try {
      // Jika saat ini ada antrean aktif 'serving' atau 'calling', tandai selesai agar antrean bergeser ke berikutnya
      if (currentActive != null &&
          (currentActive.status == 'calling' || currentActive.status == 'serving')) {
        await _repository.completeQueue(currentActive.id);
      }

      final waitingQueues = allQueues
          .where((q) => q.status == 'waiting' && q.id != currentActive?.id)
          .toList()
        ..sort((a, b) => a.queueNumber.compareTo(b.queueNumber));

      if (waitingQueues.isEmpty) {
        state = const AsyncValue.data(null);
        return null;
      }

      final nextQueue = waitingQueues.first;
      await _repository.callQueue(nextQueue.id);
      state = const AsyncValue.data(null);
      return nextQueue;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }

  Future<void> startServing(String queueId) async {
    state = const AsyncValue.loading();
    try {
      await _repository.startServing(queueId);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> completeQueue(String queueId) async {
    state = const AsyncValue.loading();
    try {
      await _repository.completeQueue(queueId);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> skipQueue(String queueId) async {
    state = const AsyncValue.loading();
    try {
      await _repository.skipQueue(queueId);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> recallQueue(String queueId) async {
    state = const AsyncValue.loading();
    try {
      await _repository.recallQueue(queueId);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<AdminQueueEntity?> createWalkInQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
    String? serviceName,
    double? servicePrice,
  }) async {
    state = const AsyncValue.loading();
    try {
      final res = await _repository.createWalkInQueue(
        tenantId: tenantId,
        customerName: customerName,
        customerPhone: customerPhone,
        serviceId: serviceId,
        serviceName: serviceName,
        servicePrice: servicePrice,
      );
      await _ref.read(subscriptionRepositoryProvider).incrementQueueUsage(tenantId);
      state = const AsyncValue.data(null);
      return res;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }

  Future<AdminQueueEntity?> verifyQueueByQr(String tenantId, String qrValue) async {
    return await _repository.getQueueById(tenantId, qrValue);
  }
}

final adminDashboardControllerProvider =
    StateNotifierProvider<AdminDashboardController, AsyncValue<void>>((ref) {
  final repo = ref.watch(adminQueueRepositoryProvider);
  return AdminDashboardController(repo, ref);
});

// =============================================================================
// CONTROLLER MANAJEMEN LAYANAN (TAB 2)
// =============================================================================
class AdminServicesNotifier extends StateNotifier<AsyncValue<List<AdminServiceEntity>>> {
  final AdminMerchantDataSource _ds;
  final String tenantId;

  AdminServicesNotifier(this._ds, this.tenantId) : super(const AsyncValue.loading()) {
    loadServices();
  }

  Future<void> loadServices() async {
    state = const AsyncValue.loading();
    try {
      final items = await _ds.getServices(tenantId);
      state = AsyncValue.data(items);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> addService({
    required String name,
    required double price,
    required int durationMinutes,
    required String prefix,
  }) async {
    final current = state.valueOrNull ?? [];
    final created = await _ds.addService(
      AdminServiceEntity(
        id: '',
        tenantId: tenantId,
        name: name,
        price: price,
        durationMinutes: durationMinutes,
        prefix: prefix.isEmpty ? 'A' : prefix.toUpperCase(),
        isActive: true,
      ),
    );
    state = AsyncValue.data([...current, created]);
  }

  Future<void> updateService(AdminServiceEntity updated) async {
    final current = state.valueOrNull ?? [];
    final saved = await _ds.updateService(updated);
    state = AsyncValue.data(
      current.map((e) => e.id == saved.id ? saved : e).toList(),
    );
  }

  Future<void> toggleServiceActive(AdminServiceEntity service, bool active) async {
    await updateService(service.copyWith(isActive: active));
  }

  Future<void> deleteService(String serviceId) async {
    final current = state.valueOrNull ?? [];
    await _ds.deleteService(tenantId, serviceId);
    state = AsyncValue.data(current.where((e) => e.id != serviceId).toList());
  }
}

final adminServicesProvider = StateNotifierProvider.family<
    AdminServicesNotifier, AsyncValue<List<AdminServiceEntity>>, String>((ref, tenantId) {
  final ds = ref.watch(adminMerchantDataSourceProvider);
  return AdminServicesNotifier(ds, tenantId);
});

// =============================================================================
// CONTROLLER PENGATURAN TOKO & QR (TAB 3)
// =============================================================================
class AdminStoreSettingsNotifier extends StateNotifier<AsyncValue<AdminStoreSettingsEntity>> {
  final AdminMerchantDataSource _ds;
  final String tenantId;

  AdminStoreSettingsNotifier(this._ds, this.tenantId) : super(const AsyncValue.loading()) {
    loadSettings();
  }

  Future<void> loadSettings() async {
    state = const AsyncValue.loading();
    try {
      final settings = await _ds.getStoreSettings(tenantId);
      state = AsyncValue.data(settings);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> saveSettings(AdminStoreSettingsEntity settings) async {
    final saved = await _ds.saveStoreSettings(settings);
    state = AsyncValue.data(saved);
  }
}

final adminStoreSettingsProvider = StateNotifierProvider.family<
    AdminStoreSettingsNotifier, AsyncValue<AdminStoreSettingsEntity>, String>((ref, tenantId) {
  final ds = ref.watch(adminMerchantDataSourceProvider);
  return AdminStoreSettingsNotifier(ds, tenantId);
});
