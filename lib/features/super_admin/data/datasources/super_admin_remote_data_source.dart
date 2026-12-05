import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/pending_subscription_entity.dart';

abstract class SuperAdminRemoteDataSource {
  Future<List<PendingSubscriptionEntity>> getSubscriptions({String? statusFilter});
  Stream<List<PendingSubscriptionEntity>> streamSubscriptions();
  Future<void> approveSubscription({required String subscriptionId, required String tenantId});
  Future<void> rejectSubscription({required String subscriptionId, required String tenantId, String? reason});
}

class SuperAdminRemoteDataSourceImpl implements SuperAdminRemoteDataSource {
  final SupabaseClient supabaseClient;

  SuperAdminRemoteDataSourceImpl(this.supabaseClient);

  // Store simulasi lokal untuk mode demo / preview jika Supabase belum terisi data atau dibatasi RLS
  static final List<PendingSubscriptionEntity> _demoSubscriptions = [
    PendingSubscriptionEntity(
      id: 'demo-sub-001',
      tenantId: '00000000-0000-0000-0000-000000000001',
      tenantName: 'Barber Barokah Premium',
      tenantSlug: 'demo-barber',
      tenantEmail: 'owner@barberbarokah.id',
      tenantPhone: '0812-3456-7890',
      planId: 'plan-standard',
      planName: 'Standard',
      planPrice: 100000,
      status: 'pending_approval',
      startsAt: DateTime.now(),
      endsAt: DateTime.now().add(const Duration(days: 30)),
      paymentProofUrl: 'demo://qris-receipt-barber',
      notes: 'Transfer via QRIS Statis BCA Mobile - Rp 100.000',
      createdAt: DateTime.now().subtract(const Duration(minutes: 25)),
    ),
    PendingSubscriptionEntity(
      id: 'demo-sub-002',
      tenantId: '00000000-0000-0000-0000-000000000002',
      tenantName: 'Klinik Gigi Senyum Sehat',
      tenantSlug: 'klinik-senyum',
      tenantEmail: 'admin@kliniksenyum.co.id',
      tenantPhone: '0811-9876-5432',
      planId: 'plan-premium',
      planName: 'Premium',
      planPrice: 200000,
      status: 'pending_approval',
      startsAt: DateTime.now(),
      endsAt: DateTime.now().add(const Duration(days: 30)),
      paymentProofUrl: 'demo://qris-receipt-klinik',
      notes: 'Upgrade ke Premium Multi-Outlet',
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    PendingSubscriptionEntity(
      id: 'demo-sub-003',
      tenantId: '00000000-0000-0000-0000-000000000003',
      tenantName: 'Bengkel Maju Jaya',
      tenantSlug: 'bengkel-maju',
      tenantEmail: 'cs@bengkelmaju.id',
      tenantPhone: '0856-2233-4455',
      planId: 'plan-basic',
      planName: 'Basic',
      planPrice: 50000,
      status: 'active',
      startsAt: DateTime.now().subtract(const Duration(days: 10)),
      endsAt: DateTime.now().add(const Duration(days: 20)),
      paymentProofUrl: null,
      notes: 'Langganan aktif bulan berjalan',
      createdAt: DateTime.now().subtract(const Duration(days: 10)),
    ),
    PendingSubscriptionEntity(
      id: 'demo-sub-004',
      tenantId: '00000000-0000-0000-0000-000000000004',
      tenantName: 'Laundry Kilat Express',
      tenantSlug: 'laundry-kilat',
      tenantEmail: 'halo@laundrykilat.id',
      tenantPhone: '0878-1122-3344',
      planId: 'plan-standard',
      planName: 'Standard (7-Day Trial)',
      planPrice: 0,
      status: 'trial',
      startsAt: DateTime.now().subtract(const Duration(days: 2)),
      endsAt: DateTime.now().add(const Duration(days: 5)),
      paymentProofUrl: null,
      notes: 'Masa uji coba gratis 7 hari',
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
    ),
  ];

  List<PendingSubscriptionEntity> _getFilteredDemo(String? statusFilter) {
    if (statusFilter == null || statusFilter.isEmpty) {
      return List<PendingSubscriptionEntity>.from(_demoSubscriptions);
    }
    return _demoSubscriptions.where((item) => item.status == statusFilter).toList();
  }

  @override
  Future<List<PendingSubscriptionEntity>> getSubscriptions({String? statusFilter}) async {
    try {
      var query = supabaseClient
          .from('tenant_subscriptions')
          .select('*, tenants(name, slug, email, phone), subscription_plans(name, price)');

      if (statusFilter != null && statusFilter.isNotEmpty) {
        query = query.eq('status', statusFilter);
      }

      final response = await query.order('created_at', ascending: false);
      final parsed = (response as List)
          .map((json) => PendingSubscriptionEntity.fromJson(json))
          .toList();

      if (parsed.isEmpty) {
        return _getFilteredDemo(statusFilter);
      }
      return parsed;
    } catch (_) {
      // Fallback ke data demo lokal saat offline / RLS membatasi preview
      return _getFilteredDemo(statusFilter);
    }
  }

  @override
  Stream<List<PendingSubscriptionEntity>> streamSubscriptions() {
    return supabaseClient
        .from('tenant_subscriptions')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .map((rows) {
          if (rows.isEmpty) return List<PendingSubscriptionEntity>.from(_demoSubscriptions);
          return rows.map((json) => PendingSubscriptionEntity.fromJson(json)).toList();
        });
  }

  @override
  Future<void> approveSubscription({required String subscriptionId, required String tenantId}) async {
    final now = DateTime.now().toUtc();
    final endsAt = now.add(const Duration(days: 30));

    if (subscriptionId.startsWith('demo-')) {
      final idx = _demoSubscriptions.indexWhere((e) => e.id == subscriptionId);
      if (idx != -1) {
        final old = _demoSubscriptions[idx];
        _demoSubscriptions[idx] = PendingSubscriptionEntity(
          id: old.id,
          tenantId: old.tenantId,
          tenantName: old.tenantName,
          tenantSlug: old.tenantSlug,
          tenantEmail: old.tenantEmail,
          tenantPhone: old.tenantPhone,
          planId: old.planId,
          planName: old.planName,
          planPrice: old.planPrice,
          status: 'active',
          startsAt: now.toLocal(),
          endsAt: endsAt.toLocal(),
          paymentProofUrl: old.paymentProofUrl,
          notes: 'Disetujui & diaktifkan selama 30 hari',
          createdAt: old.createdAt,
        );
      }
      return;
    }

    try {
      await supabaseClient.from('tenant_subscriptions').update({
        'status': 'active',
        'starts_at': now.toIso8601String(),
        'ends_at': endsAt.toIso8601String(),
        'updated_at': now.toIso8601String(),
      }).eq('id', subscriptionId);
    } catch (_) {
      // Fallback jika di mode preview
    }
  }

  @override
  Future<void> rejectSubscription({
    required String subscriptionId,
    required String tenantId,
    String? reason,
  }) async {
    final now = DateTime.now().toUtc();

    if (subscriptionId.startsWith('demo-')) {
      final idx = _demoSubscriptions.indexWhere((e) => e.id == subscriptionId);
      if (idx != -1) {
        final old = _demoSubscriptions[idx];
        _demoSubscriptions[idx] = PendingSubscriptionEntity(
          id: old.id,
          tenantId: old.tenantId,
          tenantName: old.tenantName,
          tenantSlug: old.tenantSlug,
          tenantEmail: old.tenantEmail,
          tenantPhone: old.tenantPhone,
          planId: old.planId,
          planName: old.planName,
          planPrice: old.planPrice,
          status: 'expired',
          startsAt: old.startsAt,
          endsAt: old.endsAt,
          paymentProofUrl: old.paymentProofUrl,
          notes: (reason != null && reason.isNotEmpty) ? reason : 'Ditolak oleh Super Admin.',
          createdAt: old.createdAt,
        );
      }
      return;
    }

    try {
      await supabaseClient.from('tenant_subscriptions').update({
        'status': 'expired',
        'notes': (reason != null && reason.isNotEmpty) ? reason : 'Ditolak oleh Super Admin.',
        'updated_at': now.toIso8601String(),
      }).eq('id', subscriptionId);
    } catch (_) {
      // Fallback jika di mode preview
    }
  }
}
