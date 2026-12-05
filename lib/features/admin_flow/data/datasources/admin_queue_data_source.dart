import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/admin_queue_model.dart';

abstract class AdminQueueDataSource {
  Stream<List<AdminQueueModel>> streamTodayQueues(String tenantId);
  Future<void> updateQueueStatus({
    required String queueId,
    required String status,
    Map<String, dynamic>? extraFields,
  });
  Future<AdminQueueModel> createWalkInQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
    String? serviceName,
    double? servicePrice,
  });
  Future<AdminQueueModel?> getQueueById(String tenantId, String queueIdOrCode);
}

class AdminQueueDataSourceImpl implements AdminQueueDataSource {
  final SupabaseClient supabaseClient;

  AdminQueueDataSourceImpl(this.supabaseClient);

  // Store simulasi lokal per tenant untuk preview & offline fallback
  static final Map<String, List<AdminQueueModel>> _demoQueuesByTenant = {};
  static final StreamController<void> _demoQueueStreamCtrl = StreamController<void>.broadcast();

  static bool _isUuid(String id) => RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(id);

  static List<AdminQueueModel> _getOrCreateDemoQueues(String tenantId) {
    return _demoQueuesByTenant.putIfAbsent(tenantId, () {
      final now = DateTime.now();
      return [
        AdminQueueModel(
          id: 'demo-q-1',
          tenantId: tenantId,
          serviceId: 'srv-001',
          serviceName: 'Gentleman Haircut & Styling',
          servicePrice: 45000,
          customerName: 'Raka Pratama',
          customerPhone: '0812-1111-2222',
          queueNumber: 1,
          queueDate: now,
          type: 'live',
          status: 'completed',
          recallCount: 0,
          calledAt: now.subtract(const Duration(minutes: 40)),
          servingAt: now.subtract(const Duration(minutes: 38)),
          completedAt: now.subtract(const Duration(minutes: 12)),
          createdAt: now.subtract(const Duration(minutes: 55)),
        ),
        AdminQueueModel(
          id: 'demo-q-2',
          tenantId: tenantId,
          serviceId: 'srv-001',
          serviceName: 'Gentleman Haircut & Styling',
          servicePrice: 45000,
          customerName: 'Budi Santoso',
          customerPhone: '0812-3456-7890',
          queueNumber: 2,
          queueDate: now,
          type: 'live',
          status: 'serving',
          recallCount: 0,
          calledAt: now.subtract(const Duration(minutes: 8)),
          servingAt: now.subtract(const Duration(minutes: 6)),
          createdAt: now.subtract(const Duration(minutes: 35)),
        ),
        AdminQueueModel(
          id: 'demo-q-3',
          tenantId: tenantId,
          serviceId: 'srv-002',
          serviceName: 'Beard Trim & Hot Towel Shave',
          servicePrice: 25000,
          customerName: 'Andi Wijaya',
          customerPhone: '0813-4567-8901',
          queueNumber: 3,
          queueDate: now,
          type: 'live',
          status: 'waiting',
          recallCount: 0,
          createdAt: now.subtract(const Duration(minutes: 25)),
        ),
        AdminQueueModel(
          id: 'demo-q-4',
          tenantId: tenantId,
          serviceId: 'srv-003',
          serviceName: 'Full Treatment (Potong + Cuci)',
          servicePrice: 75000,
          customerName: 'Dimas Saputra',
          customerPhone: '0857-9988-7766',
          queueNumber: 4,
          queueDate: now,
          type: 'booking',
          bookingTime: now.add(const Duration(minutes: 30)),
          status: 'waiting',
          recallCount: 0,
          createdAt: now.subtract(const Duration(minutes: 15)),
        ),
        AdminQueueModel(
          id: 'demo-q-5',
          tenantId: tenantId,
          serviceId: 'srv-001',
          serviceName: 'Gentleman Haircut & Styling',
          servicePrice: 45000,
          customerName: 'Fajar Nugroho (Walk-In)',
          customerPhone: '0821-3344-5566',
          queueNumber: 5,
          queueDate: now,
          type: 'live',
          status: 'waiting',
          recallCount: 0,
          createdAt: now.subtract(const Duration(minutes: 5)),
        ),
      ];
    });
  }

  @override
  Stream<List<AdminQueueModel>> streamTodayQueues(String tenantId) async* {
    if (!_isUuid(tenantId)) {
      yield List<AdminQueueModel>.from(_getOrCreateDemoQueues(tenantId));
      await for (final _ in _demoQueueStreamCtrl.stream) {
        yield List<AdminQueueModel>.from(_getOrCreateDemoQueues(tenantId));
      }
      return;
    }

    try {
      await for (final list in supabaseClient
          .from('queues')
          .stream(primaryKey: ['id'])
          .eq('tenant_id', tenantId)
          .order('queue_number', ascending: true)) {
        if (list.isEmpty) {
          yield List<AdminQueueModel>.from(_getOrCreateDemoQueues(tenantId));
        } else {
          yield list.map((json) => AdminQueueModel.fromJson(json)).toList();
        }
      }
    } catch (_) {
      yield List<AdminQueueModel>.from(_getOrCreateDemoQueues(tenantId));
      await for (final _ in _demoQueueStreamCtrl.stream) {
        yield List<AdminQueueModel>.from(_getOrCreateDemoQueues(tenantId));
      }
    }
  }

  @override
  Future<void> updateQueueStatus({
    required String queueId,
    required String status,
    Map<String, dynamic>? extraFields,
  }) async {
    // Update in demo store if present
    bool updatedDemo = false;
    for (final entry in _demoQueuesByTenant.entries) {
      final list = entry.value;
      final idx = list.indexWhere((q) => q.id == queueId);
      if (idx != -1) {
        final q = list[idx];
        final now = DateTime.now();
        list[idx] = AdminQueueModel(
          id: q.id,
          tenantId: q.tenantId,
          customerId: q.customerId,
          serviceId: q.serviceId,
          serviceName: q.serviceName,
          servicePrice: q.servicePrice,
          customerName: q.customerName,
          customerPhone: q.customerPhone,
          queueNumber: q.queueNumber,
          queueDate: q.queueDate,
          bookingTime: q.bookingTime,
          type: q.type,
          status: status,
          recallCount: (extraFields?['recall_count'] as int?) ?? q.recallCount,
          calledAt: extraFields?['called_at'] != null ? now : q.calledAt,
          servingAt: extraFields?['serving_at'] != null ? now : q.servingAt,
          completedAt: extraFields?['completed_at'] != null ? now : q.completedAt,
          createdAt: q.createdAt,
        );
        updatedDemo = true;
      }
    }
    if (updatedDemo) {
      _demoQueueStreamCtrl.add(null);
      if (queueId.startsWith('demo-')) return;
    }

    try {
      final updates = <String, dynamic>{
        'status': status,
        ...?extraFields,
      };
      await supabaseClient.from('queues').update(updates).eq('id', queueId);
    } catch (_) {
      // Fallback aman untuk preview
    }
  }

  @override
  Future<AdminQueueModel> createWalkInQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
    String? serviceName,
    double? servicePrice,
  }) async {
    if (!_isUuid(tenantId)) {
      final list = _getOrCreateDemoQueues(tenantId);
      final nextNumber = list.isEmpty
          ? 1
          : list.map((e) => e.queueNumber).reduce((a, b) => a > b ? a : b) + 1;
      final now = DateTime.now();
      final created = AdminQueueModel(
        id: 'demo-q-${now.millisecondsSinceEpoch}',
        tenantId: tenantId,
        serviceId: serviceId,
        serviceName: serviceName ?? 'Layanan Walk-In',
        servicePrice: servicePrice ?? 45000,
        customerName: '$customerName (Walk-In)',
        customerPhone: customerPhone,
        queueNumber: nextNumber,
        queueDate: now,
        type: 'live',
        status: 'waiting',
        recallCount: 0,
        createdAt: now,
      );
      list.add(created);
      _demoQueueStreamCtrl.add(null);
      return created;
    }

    try {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final response = await supabaseClient
          .from('queues')
          .insert({
            'tenant_id': tenantId,
            'customer_name': customerName,
            'customer_phone': customerPhone,
            'service_id': serviceId,
            'queue_date': today,
            'type': 'live',
            'status': 'waiting',
          })
          .select()
          .single();

      return AdminQueueModel.fromJson(response);
    } catch (_) {
      // Fallback jika insert gagal di mode preview
      final list = _getOrCreateDemoQueues(tenantId);
      final nextNumber = list.isEmpty
          ? 1
          : list.map((e) => e.queueNumber).reduce((a, b) => a > b ? a : b) + 1;
      final now = DateTime.now();
      final created = AdminQueueModel(
        id: 'demo-q-${now.millisecondsSinceEpoch}',
        tenantId: tenantId,
        serviceId: serviceId,
        serviceName: serviceName ?? 'Layanan Walk-In',
        servicePrice: servicePrice ?? 45000,
        customerName: '$customerName (Walk-In)',
        customerPhone: customerPhone,
        queueNumber: nextNumber,
        queueDate: now,
        type: 'live',
        status: 'waiting',
        recallCount: 0,
        createdAt: now,
      );
      list.add(created);
      _demoQueueStreamCtrl.add(null);
      return created;
    }
  }

  @override
  Future<AdminQueueModel?> getQueueById(String tenantId, String queueIdOrCode) async {
    final normalized = queueIdOrCode.trim();
    // Cek di demo store terlebih dahulu
    final demoList = _getOrCreateDemoQueues(tenantId);
    for (final q in demoList) {
      if (q.id == normalized ||
          q.formattedQueueNumber.toLowerCase() == normalized.toLowerCase() ||
          normalized.contains(q.id)) {
        return q;
      }
    }

    if (!_isUuid(normalized)) return null;

    try {
      final res = await supabaseClient
          .from('queues')
          .select('*, services(name, price)')
          .eq('id', normalized)
          .maybeSingle();
      if (res == null) return null;
      return AdminQueueModel.fromJson(res);
    } catch (_) {
      return null;
    }
  }
}
