import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/datasources/admin_merchant_data_source.dart';
import '../../data/repositories/admin_queue_repository_impl.dart';
import '../../domain/entities/admin_queue_entity.dart';
import '../../domain/entities/admin_service_entity.dart';
import '../../domain/entities/admin_store_settings_entity.dart';
import '../../domain/repositories/admin_queue_repository.dart';

final adminQueueRepositoryProvider = Provider<AdminQueueRepository>((ref) {
  return AdminQueueRepositoryImpl();
});

final adminMerchantDataSourceProvider = Provider<AdminMerchantDataSource>((ref) {
  return AdminMerchantDataSource();
});

final adminQueuesStreamProvider =
    StreamProvider.family<List<AdminQueueEntity>, String>((ref, tenantId) {
  final repo = ref.watch(adminQueueRepositoryProvider);
  return repo.streamQueuesToday(tenantId);
});

final adminServicesProvider =
    FutureProvider.family<List<AdminServiceEntity>, String>((ref, tenantId) {
  return ref.watch(adminMerchantDataSourceProvider).getServices(tenantId);
});

final adminStoreSettingsProvider =
    FutureProvider.family<AdminStoreSettingsEntity, String>((ref, tenantId) {
  return ref.watch(adminMerchantDataSourceProvider).getStoreSettings(tenantId);
});
