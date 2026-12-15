import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../subscription/data/models/subscription_plan_model.dart';
import '../../domain/entities/pending_subscription_entity.dart';

class SuperAdminRemoteDataSource {
  final SupabaseClient _client;

  SuperAdminRemoteDataSource({SupabaseClient? client})
      : _client = client ?? SupabaseService.instance.client;

  Future<SuperAdminDashboardBundle> getDashboardBundle() async {
    try {
      final now = DateTime.now();
      final monthStartUtc = DateTime(now.year, now.month, 1).toUtc();

      // 1. Ambil seluruh tenant
      final tenantRows = await _client
          .from('tenants')
          .select('id, name, slug, business_type, phone, is_active, created_at')
          .order('created_at', ascending: false);

      // 2. Ambil seluruh langganan + join tenants & subscription_plans
      final subRows = await _client
          .from('tenant_subscriptions')
          .select(
            '*, tenants(name, slug), subscription_plans(id, name, price, max_monthly_queues)',
          )
          .order('updated_at', ascending: false)
          .order('created_at', ascending: false);

      // 3. Ambil master paket langganan
      final planRows = await _client
          .from('subscription_plans')
          .select('*')
          .order('price', ascending: true);

      // 4. Ambil transaksi antrean bulan berjalan untuk hitung kuota terpakai per tenant
      final queueRows = await _client
          .from('queues')
          .select('tenant_id, created_at')
          .gte('queue_date', DateFormatter.formatDbDate(monthStartUtc.toLocal()));

      // 5. Ambil pengaturan QRIS Statis platform
      PlatformSettingsEntity platformSettings;
      try {
        final settingsRow = await _client
            .from('platform_settings')
            .select('*')
            .eq('id', 'default')
            .maybeSingle();

        platformSettings = settingsRow != null
            ? PlatformSettingsEntity.fromJson(settingsRow)
            : PlatformSettingsEntity(
                id: 'default',
                qrisMerchantName: AppConstants.qrisMerchantName,
                qrisNmid: AppConstants.qrisNmid,
                bankAccountInfo: AppConstants.bankAccountInfo,
                updatedAt: now,
              );
      } catch (_) {
        platformSettings = PlatformSettingsEntity(
          id: 'default',
          qrisMerchantName: AppConstants.qrisMerchantName,
          qrisNmid: AppConstants.qrisNmid,
          bankAccountInfo: AppConstants.bankAccountInfo,
          updatedAt: now,
        );
      }

      final plans = (planRows as List)
          .map(
            (e) => SubscriptionPlanModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList();

      final subscriptions = (subRows as List)
          .map(
            (e) => PendingSubscriptionEntity.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList();

      final pendingList =
          subscriptions.where((s) => s.isPendingVerification).toList();

      // Peta langganan terbaru per tenant_id + metadata max_monthly_queues
      final latestSubByTenant = <String, Map<String, dynamic>>{};
      for (final raw in subRows) {
        final map = Map<String, dynamic>.from(raw as Map);
        final tid = map['tenant_id']?.toString() ?? '';
        if (tid.isNotEmpty && !latestSubByTenant.containsKey(tid)) {
          latestSubByTenant[tid] = map;
        }
      }

      // Kelompokkan waktu antrean per tenant
      final queueTimestampsByTenant = <String, List<DateTime>>{};
      for (final q in queueRows as List) {
        final map = Map<String, dynamic>.from(q as Map);
        final tid = map['tenant_id']?.toString() ?? '';
        final createdAt =
            DateTime.tryParse(map['created_at']?.toString() ?? '')?.toUtc();
        if (tid.isNotEmpty && createdAt != null) {
          queueTimestampsByTenant.putIfAbsent(tid, () => []).add(createdAt);
        }
      }

      final tenantOverviews = (tenantRows as List).map((raw) {
        final t = Map<String, dynamic>.from(raw as Map);
        final tenantId = t['id']?.toString() ?? '';
        final subMap = latestSubByTenant[tenantId];
        final planMap = subMap?['subscription_plans'] is Map
            ? Map<String, dynamic>.from(subMap!['subscription_plans'] as Map)
            : const <String, dynamic>{};

        final quotaResetAt = DateTime.tryParse(
          subMap?['quota_reset_at']?.toString() ?? '',
        )?.toUtc();
        final effectiveWindowStart = (quotaResetAt != null &&
                quotaResetAt.isAfter(monthStartUtc))
            ? quotaResetAt
            : monthStartUtc;

        final usedCount = (queueTimestampsByTenant[tenantId] ?? const [])
            .where((dt) => !dt.isBefore(effectiveWindowStart))
            .length;

        return TenantOverviewEntity(
          tenantId: tenantId,
          tenantName: t['name']?.toString() ?? 'Merchant Qantri',
          tenantSlug: t['slug']?.toString() ?? '-',
          businessType: t['business_type']?.toString() ?? 'Umum',
          phone: t['phone']?.toString(),
          isActive: t['is_active'] as bool? ?? true,
          createdAt:
              DateTime.tryParse(t['created_at']?.toString() ?? '') ?? now,
          subscriptionId: subMap?['id']?.toString(),
          planName: planMap['name']?.toString(),
          planPrice: (planMap['price'] as num?)?.toDouble() ?? 0.0,
          subscriptionStatus: subMap?['status']?.toString() ?? 'expired',
          maxMonthlyQueues:
              (planMap['max_monthly_queues'] as num?)?.toInt() ?? 300,
          usedMonthlyQueues: usedCount,
          endsAt: DateTime.tryParse(subMap?['ends_at']?.toString() ?? ''),
          rejectionReason: subMap?['rejection_reason']?.toString() ??
              subMap?['notes']?.toString(),
        );
      }).toList();

      final activeSubs = subscriptions
          .where((s) => s.status == 'active' && s.endsAt.isAfter(now))
          .toList();

      final estimatedRevenue = activeSubs.fold<double>(
        0.0,
        (sum, s) => sum + s.planPrice,
      );

      final kpi = SuperAdminKpiSummary(
        totalMerchants: tenantOverviews.length,
        activeSubscriptions: activeSubs.length,
        pendingVerifications: pendingList.length,
        estimatedVerifiedRevenue: estimatedRevenue,
      );

      return SuperAdminDashboardBundle(
        kpi: kpi,
        pendingVerifications: pendingList,
        tenants: tenantOverviews,
        plans: plans,
        platformSettings: platformSettings,
      );
    } on PostgrestException catch (e) {
      throw ServerAppException(
        'Gagal memuat dashboard Super Admin: ${e.message}',
      );
    }
  }

  Future<void> approveSubscription(String subscriptionId) async {
    try {
      final now = DateTime.now().toUtc();
      await _client.from('tenant_subscriptions').update({
        'status': 'active',
        'starts_at': now.toIso8601String(),
        'ends_at': now.add(const Duration(days: 30)).toIso8601String(),
        'quota_reset_at': now.toIso8601String(),
        'rejection_reason': null,
        'notes': null,
        'updated_at': now.toIso8601String(),
      }).eq('id', subscriptionId);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal menyetujui langganan: ${e.message}');
    }
  }

  Future<void> rejectSubscription({
    required String subscriptionId,
    required String reason,
  }) async {
    final trimmed = reason.trim();
    if (trimmed.isEmpty) {
      throw const ValidationAppException(
        'Alasan penolakan wajib diisi agar merchant dapat memperbaiki bukti transfer.',
      );
    }
    try {
      final now = DateTime.now().toUtc();
      await _client.from('tenant_subscriptions').update({
        'status': 'rejected',
        'rejection_reason': trimmed,
        'notes': trimmed,
        'updated_at': now.toIso8601String(),
      }).eq('id', subscriptionId);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal menolak pengajuan: ${e.message}');
    }
  }

  Future<void> extendSubscription30Days({
    required String tenantId,
    String? subscriptionId,
    DateTime? currentEndsAt,
  }) async {
    try {
      final now = DateTime.now().toUtc();
      final baseEnd = (currentEndsAt != null && currentEndsAt.toUtc().isAfter(now))
          ? currentEndsAt.toUtc()
          : now;
      final nextEnd = baseEnd.add(const Duration(days: 30));

      if (subscriptionId != null && subscriptionId.isNotEmpty) {
        await _client.from('tenant_subscriptions').update({
          'status': 'active',
          'ends_at': nextEnd.toIso8601String(),
          'rejection_reason': null,
          'updated_at': now.toIso8601String(),
        }).eq('id', subscriptionId);
        return;
      }

      // Jika tenant belum memiliki baris langganan, gunakan paket Basic/Standard pertama
      final planRow = await _client
          .from('subscription_plans')
          .select('id')
          .order('price', ascending: true)
          .limit(1)
          .single();

      await _client.from('tenant_subscriptions').insert({
        'tenant_id': tenantId,
        'plan_id': planRow['id'].toString(),
        'status': 'active',
        'starts_at': now.toIso8601String(),
        'ends_at': nextEnd.toIso8601String(),
        'quota_reset_at': now.toIso8601String(),
      });
    } on PostgrestException catch (e) {
      throw ServerAppException(
        'Gagal memperpanjang masa aktif merchant: ${e.message}',
      );
    }
  }

  Future<void> toggleTenantActive({
    required String tenantId,
    required bool isActive,
  }) async {
    try {
      await _client.from('tenants').update({
        'is_active': isActive,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', tenantId);
    } on PostgrestException catch (e) {
      throw ServerAppException(
        'Gagal mengubah status akses toko: ${e.message}',
      );
    }
  }

  Future<void> updateSubscriptionPlan({
    required String planId,
    required double price,
    required int maxMonthlyQueues,
  }) async {
    if (price < 0) {
      throw const ValidationAppException('Harga paket tidak boleh negatif.');
    }
    try {
      await _client.from('subscription_plans').update({
        'price': price,
        'max_monthly_queues': maxMonthlyQueues,
      }).eq('id', planId);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memperbarui paket: ${e.message}');
    }
  }

  Future<String> uploadOfficialQrisImage({
    required Uint8List imageBytes,
    required String fileName,
  }) async {
    if (imageBytes.lengthInBytes > 5 * 1024 * 1024) {
      throw const ValidationAppException(
        'Ukuran gambar QRIS maksimal 5 MB.',
      );
    }

    final lower = fileName.toLowerCase();
    final ext = lower.endsWith('.png')
        ? 'png'
        : lower.endsWith('.webp')
            ? 'webp'
            : 'jpg';
    final contentType = ext == 'png'
        ? 'image/png'
        : ext == 'webp'
            ? 'image/webp'
            : 'image/jpeg';

    try {
      final path = 'qris/qris_official_${DateTime.now().millisecondsSinceEpoch}.$ext';
      await _client.storage.from('platform_assets').uploadBinary(
            path,
            imageBytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: contentType,
            ),
          );

      final publicUrl =
          _client.storage.from('platform_assets').getPublicUrl(path);

      await _client.from('platform_settings').upsert({
        'id': 'default',
        'qris_image_url': publicUrl,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });

      return publicUrl;
    } on StorageException catch (e) {
      throw ServerAppException(
        'Gagal mengunggah gambar QRIS ke bucket platform_assets: ${e.message}',
      );
    } on PostgrestException catch (e) {
      throw ServerAppException(
        'Gagal menyimpan URL QRIS ke platform_settings: ${e.message}',
      );
    }
  }
}
