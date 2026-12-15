import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/queue_repository_impl.dart';
import '../../domain/entities/queue_ticket_entity.dart';
import '../../domain/entities/tenant_entity.dart';
import '../../domain/repositories/queue_repository.dart';

final queueRepositoryProvider = Provider<QueueRepository>((ref) {
  return QueueRepositoryImpl();
});

final activeTenantsProvider = FutureProvider<List<TenantEntity>>((ref) async {
  final repo = ref.watch(queueRepositoryProvider);
  return repo.getActiveTenants();
});

final tenantDetailBySlugProvider =
    FutureProvider.family<TenantEntity, String>((ref, slug) async {
  final repo = ref.watch(queueRepositoryProvider);
  return repo.getTenantBySlug(slug);
});

final customerActiveTicketsProvider =
    FutureProvider.family<List<QueueTicketEntity>, String>(
        (ref, customerId) async {
  final repo = ref.watch(queueRepositoryProvider);
  return repo.getCustomerActiveTicketsToday(customerId);
});

final customerQueueHistoryProvider =
    FutureProvider.family<List<QueueTicketEntity>, String>(
        (ref, customerId) async {
  final repo = ref.watch(queueRepositoryProvider);
  return repo.getCustomerQueueHistory(customerId);
});

final ticketByIdProvider =
    FutureProvider.family<QueueTicketEntity, String>((ref, queueId) async {
  final repo = ref.watch(queueRepositoryProvider);
  return repo.getTicketById(queueId);
});

final tenantQueuesStreamProvider = StreamProvider.family<List<QueueTicketEntity>,
    ({String tenantId, String queueDate})>((ref, args) {
  final repo = ref.watch(queueRepositoryProvider);
  return repo.streamTenantQueuesToday(args.tenantId, args.queueDate);
});
