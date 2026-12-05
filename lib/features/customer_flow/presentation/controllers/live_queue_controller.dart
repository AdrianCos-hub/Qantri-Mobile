import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/supabase_client.dart';
import '../../../../core/services/notification_service.dart';
import '../../data/datasources/queue_remote_data_source.dart';
import '../../data/repositories/queue_repository_impl.dart';
import '../../domain/entities/queue_ticket_entity.dart';
import '../../domain/entities/tenant_entity.dart';
import '../../domain/repositories/queue_repository.dart';

final queueRemoteDataSourceProvider = Provider<QueueRemoteDataSource>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return QueueRemoteDataSourceImpl(supabase);
});

final queueRepositoryProvider = Provider<QueueRepository>((ref) {
  final remote = ref.watch(queueRemoteDataSourceProvider);
  return QueueRepositoryImpl(remote);
});

final tenantBySlugProvider =
    FutureProvider.family<TenantEntity?, String>((ref, slug) async {
  final repository = ref.watch(queueRepositoryProvider);
  return await repository.getTenantBySlug(slug);
});

final activeTenantQueuesStreamProvider =
    StreamProvider.family<List<QueueTicketEntity>, String>((ref, tenantId) {
  final repository = ref.watch(queueRepositoryProvider);
  return repository.streamTenantActiveQueues(tenantId);
});

final liveTicketStreamProvider =
    StreamProvider.family<QueueTicketEntity?, String>((ref, queueId) {
  final repository = ref.watch(queueRepositoryProvider);
  return repository.streamLiveTicket(queueId);
});

class UserActiveQueueNotifier extends StateNotifier<AsyncValue<QueueTicketEntity?>> {
  final QueueRepository _repository;
  final String _tenantId;

  UserActiveQueueNotifier(this._repository, this._tenantId)
      : super(const AsyncValue.loading()) {
    refreshQueue();
  }

  Future<void> refreshQueue() async {
    try {
      final queue = await _repository.getActiveUserQueue(_tenantId);
      state = AsyncValue.data(queue);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<QueueTicketEntity?> takeQueue({
    required String customerName,
    required String customerPhone,
    String? serviceId,
  }) async {
    state = const AsyncValue.loading();
    try {
      final token = await NotificationService.instance.getDeviceToken();
      final newQueue = await _repository.takeLiveQueue(
        tenantId: _tenantId,
        customerName: customerName,
        customerPhone: customerPhone,
        serviceId: serviceId,
        fcmToken: token,
      );
      state = AsyncValue.data(newQueue);
      return newQueue;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<QueueTicketEntity?> bookQueue({
    required String customerName,
    required String customerPhone,
    required DateTime bookingTime,
    String? serviceId,
  }) async {
    state = const AsyncValue.loading();
    try {
      final token = await NotificationService.instance.getDeviceToken();
      final newQueue = await _repository.bookQueue(
        tenantId: _tenantId,
        customerName: customerName,
        customerPhone: customerPhone,
        bookingTime: bookingTime,
        serviceId: serviceId,
        fcmToken: token,
      );
      state = AsyncValue.data(newQueue);
      return newQueue;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> cancelQueue(String queueId) async {
    try {
      await _repository.cancelQueue(queueId);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final userActiveQueueProvider = StateNotifierProvider.family<
    UserActiveQueueNotifier, AsyncValue<QueueTicketEntity?>, String>(
  (ref, tenantId) {
    final repository = ref.watch(queueRepositoryProvider);
    return UserActiveQueueNotifier(repository, tenantId);
  },
);
