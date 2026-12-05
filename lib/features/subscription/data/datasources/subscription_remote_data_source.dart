import 'dart:async';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/subscription_entity.dart';
import '../models/subscription_plan_model.dart';

abstract class SubscriptionRemoteDataSource {
  Future<List<SubscriptionPlanModel>> getSubscriptionPlans();
  Future<String> uploadPaymentProofFile({required XFile file, required String tenantId});
  Future<void> submitPaymentProof({
    required String tenantId,
    required String planId,
    required String paymentProofUrl,
  });
  Stream<SubscriptionEntity?> streamSubscription(String tenantId);
  Future<void> incrementQueueUsage(String tenantId);
  Future<void> setTrialForNewTenant(String tenantId);
  Future<void> requestUpgrade({
    required String tenantId,
    required String plan,
    required String paymentProofUrl,
  });
  Future<void> approveSubscription(String tenantId);
  Future<void> rejectSubscription(String tenantId);
}

class SubscriptionRemoteDataSourceImpl implements SubscriptionRemoteDataSource {
  final SupabaseClient supabaseClient;

  SubscriptionRemoteDataSourceImpl(this.supabaseClient);

  // Fallback master paket SaaS sesuai PRD Qantri
  static const List<SubscriptionPlanModel> _fallbackPlans = [
    SubscriptionPlanModel(
      id: 'plan-basic',
      name: 'Basic',
      price: 50000,
      maxMonthlyQueues: 300,
      maxDevices: 1,
      hasPrinterSupport: false,
      hasWaGateway: false,
      description: 'Cocok untuk usaha rintisan & barbershop tunggal (Maks 300 antrean/bulan, 1 device admin).',
    ),
    SubscriptionPlanModel(
      id: 'plan-standard',
      name: 'Standard',
      price: 100000,
      maxMonthlyQueues: 1500,
      maxDevices: 3,
      hasPrinterSupport: true,
      hasWaGateway: true,
      description: 'Pilihan terbaik UMKM berkembang (Maks 1.500 antrean/bulan, 3 device, Booking 24/7, Printer Thermal).',
    ),
    SubscriptionPlanModel(
      id: 'plan-premium',
      name: 'Premium',
      price: 200000,
      maxMonthlyQueues: -1,
      maxDevices: 99,
      hasPrinterSupport: true,
      hasWaGateway: true,
      description: 'Solusi enterprise & klinik multi-cabang (Unlimited antrean & device, Multi-Outlet, laporan lengkap).',
    ),
  ];

  // Store in-memory fallback per tenantId untuk simulasi mode preview
  static final Map<String, SubscriptionEntity> _demoTenantSubs = {};
  static final StreamController<void> _demoStreamController = StreamController<void>.broadcast();

  static SubscriptionEntity _getOrCreateDemoSub(String tenantId) {
    return _demoTenantSubs.putIfAbsent(
      tenantId,
      () => SubscriptionEntity(
        id: 'demo-sub-$tenantId',
        tenantId: tenantId,
        plan: 'Standard (Trial)',
        startsAt: DateTime.now().subtract(const Duration(days: 2)),
        endsAt: DateTime.now().add(const Duration(days: 5)),
        status: 'trial',
        usedQueueCount: 42,
      ),
    );
  }

  @override
  Future<List<SubscriptionPlanModel>> getSubscriptionPlans() async {
    try {
      final response = await supabaseClient
          .from('subscription_plans')
          .select()
          .order('price', ascending: true);

      final parsed = (response as List)
          .map((json) => SubscriptionPlanModel.fromJson(json))
          .toList();

      if (parsed.isEmpty) {
        return List<SubscriptionPlanModel>.from(_fallbackPlans);
      }
      return parsed;
    } catch (_) {
      return List<SubscriptionPlanModel>.from(_fallbackPlans);
    }
  }

  @override
  Future<String> uploadPaymentProofFile({
    required XFile file,
    required String tenantId,
  }) async {
    try {
      final bytes = await file.readAsBytes();
      final ext = file.name.contains('.') ? file.name.split('.').last : 'jpg';
      final filePath = '$tenantId/proof_${DateTime.now().millisecondsSinceEpoch}.$ext';

      await supabaseClient.storage.from('payment_proofs').uploadBinary(
            filePath,
            bytes,
            fileOptions: const FileOptions(upsert: true),
          );

      return supabaseClient.storage.from('payment_proofs').getPublicUrl(filePath);
    } catch (_) {
      // Fallback preview jika storage bucket belum aktif atau offline
      return 'demo://uploaded-proof-${file.name}';
    }
  }

  @override
  Future<void> submitPaymentProof({
    required String tenantId,
    required String planId,
    required String paymentProofUrl,
  }) async {
    final now = DateTime.now();
    final endsAt = now.add(const Duration(days: 30));

    // Update demo state langsung agar UI Preview responsif seketika
    final matchedPlan = _fallbackPlans.firstWhere(
      (p) => p.id == planId || p.name.toLowerCase() == planId.toLowerCase(),
      orElse: () => _fallbackPlans[1],
    );
    final current = _getOrCreateDemoSub(tenantId);
    _demoTenantSubs[tenantId] = SubscriptionEntity(
      id: current.id,
      tenantId: tenantId,
      plan: matchedPlan.name,
      startsAt: now,
      endsAt: endsAt,
      status: 'pending_approval',
      usedQueueCount: current.usedQueueCount,
    );
    _demoStreamController.add(null);

    try {
      await supabaseClient.from('tenant_subscriptions').insert({
        'tenant_id': tenantId,
        'plan_id': planId,
        'status': 'pending_approval',
        'starts_at': now.toIso8601String(),
        'ends_at': endsAt.toIso8601String(),
        'payment_proof_url': paymentProofUrl,
      });
    } catch (_) {
      // Abaikan error jika dijalankan pada mode demo/simulasi lokal
    }
  }

  @override
  Stream<SubscriptionEntity?> streamSubscription(String tenantId) async* {
    // Emit data demo awal segera agar Gatekeeper tidak memblokir saat stream loading
    yield _getOrCreateDemoSub(tenantId);

    // Cek apakah tenantId berbentuk UUID valid sebelum query stream Supabase
    final isUuid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(tenantId);

    if (!isUuid) {
      await for (final _ in _demoStreamController.stream) {
        yield _getOrCreateDemoSub(tenantId);
      }
      return;
    }

    try {
      await for (final maps in supabaseClient
          .from('tenant_subscriptions')
          .stream(primaryKey: ['id'])
          .eq('tenant_id', tenantId)) {
        if (maps.isEmpty) {
          yield _getOrCreateDemoSub(tenantId);
        } else {
          yield SubscriptionEntity.fromJson(maps.first);
        }
      }
    } catch (_) {
      await for (final _ in _demoStreamController.stream) {
        yield _getOrCreateDemoSub(tenantId);
      }
    }
  }

  @override
  Future<void> incrementQueueUsage(String tenantId) async {
    final current = _getOrCreateDemoSub(tenantId);
    _demoTenantSubs[tenantId] = SubscriptionEntity(
      id: current.id,
      tenantId: current.tenantId,
      plan: current.plan,
      startsAt: current.startsAt,
      endsAt: current.endsAt,
      status: current.status,
      usedQueueCount: current.usedQueueCount + 1,
    );
    _demoStreamController.add(null);

    try {
      await supabaseClient.rpc('increment_queue_usage', params: {'p_tenant_id': tenantId});
    } catch (_) {
      // Gracefully continue if RPC is not present
    }
  }

  @override
  Future<void> setTrialForNewTenant(String tenantId) async {
    final now = DateTime.now().toUtc();
    final trialEnds = now.add(const Duration(days: 7));
    _demoTenantSubs[tenantId] = SubscriptionEntity(
      id: 'demo-sub-$tenantId',
      tenantId: tenantId,
      plan: 'Standard (Trial)',
      startsAt: now.toLocal(),
      endsAt: trialEnds.toLocal(),
      status: 'trial',
      usedQueueCount: 0,
    );
    _demoStreamController.add(null);

    try {
      await supabaseClient.from('tenant_subscriptions').insert({
        'tenant_id': tenantId,
        'plan_id': 'standard',
        'status': 'trial',
        'starts_at': now.toIso8601String(),
        'ends_at': trialEnds.toIso8601String(),
      });
    } catch (_) {
      // Gracefully continue in preview mode
    }
  }

  @override
  Future<void> requestUpgrade({
    required String tenantId,
    required String plan,
    required String paymentProofUrl,
  }) async {
    await submitPaymentProof(
      tenantId: tenantId,
      planId: plan,
      paymentProofUrl: paymentProofUrl,
    );
  }

  @override
  Future<void> approveSubscription(String tenantId) async {
    final now = DateTime.now().toUtc();
    final current = _getOrCreateDemoSub(tenantId);
    _demoTenantSubs[tenantId] = SubscriptionEntity(
      id: current.id,
      tenantId: tenantId,
      plan: current.plan,
      startsAt: now.toLocal(),
      endsAt: now.add(const Duration(days: 30)).toLocal(),
      status: 'active',
      usedQueueCount: current.usedQueueCount,
    );
    _demoStreamController.add(null);

    try {
      await supabaseClient.from('tenant_subscriptions').update({
        'status': 'active',
        'starts_at': now.toIso8601String(),
        'ends_at': now.add(const Duration(days: 30)).toIso8601String(),
      }).eq('tenant_id', tenantId);
    } catch (_) {}
  }

  @override
  Future<void> rejectSubscription(String tenantId) async {
    final current = _getOrCreateDemoSub(tenantId);
    _demoTenantSubs[tenantId] = SubscriptionEntity(
      id: current.id,
      tenantId: tenantId,
      plan: current.plan,
      startsAt: current.startsAt,
      endsAt: current.endsAt,
      status: 'expired',
      usedQueueCount: current.usedQueueCount,
    );
    _demoStreamController.add(null);

    try {
      await supabaseClient.from('tenant_subscriptions').update({
        'status': 'expired',
      }).eq('tenant_id', tenantId);
    } catch (_) {}
  }
}
