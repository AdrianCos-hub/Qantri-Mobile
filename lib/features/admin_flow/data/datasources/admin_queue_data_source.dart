import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../models/admin_queue_model.dart';

class AdminQueueDataSource {
  final SupabaseClient _client;

  AdminQueueDataSource({SupabaseClient? client})
      : _client = client ?? SupabaseService.instance.client;

  Stream<List<AdminQueueModel>> streamQueuesToday(String tenantId) {
    final today = DateFormatter.formatDbDate(DateTime.now());
    return _client
        .from('queues')
        .stream(primaryKey: ['id'])
        .eq('tenant_id', tenantId)
        .map((rows) {
          final list = rows
              .where((r) => r['queue_date']?.toString() == today)
              .map(
                (r) => AdminQueueModel.fromJson(Map<String, dynamic>.from(r)),
              )
              .toList();
          list.sort((a, b) => a.queueNumber.compareTo(b.queueNumber));
          return list;
        });
  }

  Future<List<AdminQueueModel>> getQueuesToday(String tenantId) async {
    try {
      final today = DateFormatter.formatDbDate(DateTime.now());
      final rows = await _client
          .from('queues')
          .select('*, services(name, prefix_code)')
          .eq('tenant_id', tenantId)
          .eq('queue_date', today)
          .order('queue_number', ascending: true);

      return (rows as List)
          .map(
            (e) =>
                AdminQueueModel.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memuat daftar antrean: ${e.message}');
    }
  }

  Future<AdminQueueModel?> callNextQueue(String tenantId) async {
    try {
      final today = DateFormatter.formatDbDate(DateTime.now());
      final nowIso = DateTime.now().toUtc().toIso8601String();

      // Selesaikan antrean aktif sebelumnya bila kasir langsung menekan Panggil Berikutnya
      await _client
          .from('queues')
          .update({
            'status': 'completed',
            'completed_at': nowIso,
          })
          .eq('tenant_id', tenantId)
          .eq('queue_date', today)
          .inFilter('status', ['calling', 'called', 'serving']);

      // Ambil antrean terdepan yang masih menunggu
      final nextRow = await _client
          .from('queues')
          .select('*, services(name, prefix_code)')
          .eq('tenant_id', tenantId)
          .eq('queue_date', today)
          .eq('status', 'waiting')
          .order('queue_number', ascending: true)
          .limit(1)
          .maybeSingle();

      if (nextRow == null) return null;

      final updated = await _client
          .from('queues')
          .update({
            'status': 'called',
            'called_at': nowIso,
          })
          .eq('id', nextRow['id'].toString())
          .select('*, services(name, prefix_code)')
          .single();

      return AdminQueueModel.fromJson(updated);
    } on PostgrestException catch (e) {
      throw ServerAppException(
        'Gagal memanggil antrean berikutnya: ${e.message}',
      );
    }
  }

  Future<void> recallQueue(String queueId) async {
    try {
      final row = await _client
          .from('queues')
          .select('recall_count, status')
          .eq('id', queueId)
          .single();

      final currentRecall = (row['recall_count'] as num?)?.toInt() ?? 0;
      if (currentRecall >= AppConstants.maxRecallCount) {
        throw const ValidationAppException(
          'Batas panggil ulang maksimal 1 kali sudah digunakan.',
        );
      }

      await _client.from('queues').update({
        'status': 'called',
        'recall_count': currentRecall + 1,
        'called_at': DateTime.now().toUtc().toIso8601String(),
        'skipped_at': null,
      }).eq('id', queueId);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memanggil ulang antrean: ${e.message}');
    }
  }

  Future<void> startServingQueue(String queueId) async {
    try {
      await _client.from('queues').update({
        'status': 'serving',
        'serving_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', queueId);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memulai layanan: ${e.message}');
    }
  }

  Future<void> completeQueue(String queueId) async {
    try {
      await _client.from('queues').update({
        'status': 'completed',
        'completed_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', queueId);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal menyelesaikan antrean: ${e.message}');
    }
  }

  Future<void> skipQueue(String queueId) async {
    try {
      await _client.from('queues').update({
        'status': 'skipped',
        'skipped_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', queueId);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal melewati antrean: ${e.message}');
    }
  }

  Future<void> expireSkippedQueue(String queueId) async {
    try {
      await _client.from('queues').update({
        'status': 'cancelled',
      }).eq('id', queueId).eq('status', 'skipped');
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal menghanguskan tiket: ${e.message}');
    }
  }

  Future<AdminQueueModel> createWalkInQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
  }) async {
    try {
      final today = DateFormatter.formatDbDate(DateTime.now());
      final payload = {
        'tenant_id': tenantId,
        'customer_id': null,
        if (serviceId != null && serviceId.isNotEmpty) 'service_id': serviceId,
        'customer_name': customerName.trim(),
        'customer_phone':
            customerPhone.trim().isEmpty ? '-' : customerPhone.trim(),
        'queue_number': 0,
        'queue_date': today,
        'type': 'live',
        'status': 'waiting',
      };

      final inserted = await _client
          .from('queues')
          .insert(payload)
          .select('*, services(name, prefix_code)')
          .single();

      return AdminQueueModel.fromJson(inserted);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal membuat tiket walk-in: ${e.message}');
    }
  }

  Future<AdminQueueModel?> verifyTicketByCode({
    required String tenantId,
    required String code,
  }) async {
    try {
      final normalized = code.trim();
      if (normalized.isEmpty) return null;

      final today = DateFormatter.formatDbDate(DateTime.now());
      final queues = await getQueuesToday(tenantId);

      for (final q in queues) {
        final formatted = DateFormatter.formatQueueNumber(
          q.queueNumber,
          prefix: q.servicePrefix,
        );
        final defaultFormatted = DateFormatter.formatQueueNumber(q.queueNumber);
        if (q.id.toLowerCase() == normalized.toLowerCase() ||
            formatted.toLowerCase() == normalized.toLowerCase() ||
            defaultFormatted.toLowerCase() == normalized.toLowerCase() ||
            normalized.toLowerCase().contains(q.id.toLowerCase())) {
          return AdminQueueModel(
            id: q.id,
            tenantId: q.tenantId,
            customerId: q.customerId,
            serviceId: q.serviceId,
            serviceName: q.serviceName,
            servicePrefix: q.servicePrefix,
            customerName: q.customerName,
            customerPhone: q.customerPhone,
            queueNumber: q.queueNumber,
            queueDate: today,
            type: q.type,
            status: q.status,
            recallCount: q.recallCount,
            calledAt: q.calledAt,
            servingAt: q.servingAt,
            skippedAt: q.skippedAt,
            completedAt: q.completedAt,
            createdAt: q.createdAt,
          );
        }
      }
      return null;
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memverifikasi tiket: ${e.message}');
    }
  }
}
