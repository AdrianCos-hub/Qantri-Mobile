import 'dart:convert';
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../super_admin/domain/entities/pending_subscription_entity.dart';
import '../../domain/entities/subscription_entity.dart';
import '../models/subscription_plan_model.dart';

class SubscriptionRemoteDataSource {
  final SupabaseClient _client;

  SubscriptionRemoteDataSource({SupabaseClient? client})
      : _client = client ?? SupabaseService.instance.client;

  Future<List<SubscriptionPlanModel>> getSubscriptionPlans() async {
    try {
      final rows = await _client
          .from('subscription_plans')
          .select('*')
          .order('price', ascending: true);

      return (rows as List)
          .map(
            (e) => SubscriptionPlanModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memuat paket langganan: ${e.message}');
    }
  }

  Future<PlatformSettingsEntity> getPlatformSettings() async {
    final now = DateTime.now();
    try {
      final row = await _client
          .from('platform_settings')
          .select('*')
          .eq('id', 'default')
          .maybeSingle();

      if (row != null) {
        return PlatformSettingsEntity.fromJson(row);
      }
    } catch (_) {
      // Fallback ke konstanta default bila tabel platform_settings belum dimigrasi
    }
    return PlatformSettingsEntity(
      id: 'default',
      qrisMerchantName: AppConstants.qrisMerchantName,
      qrisNmid: AppConstants.qrisNmid,
      bankAccountInfo: AppConstants.bankAccountInfo,
      updatedAt: now,
    );
  }

  SubscriptionEntity _mapSubscriptionRow(
    Map<String, dynamic> row, {
    required String tenantId,
    required int usedMonthlyQueues,
  }) {
    final now = DateTime.now();
    final planMap = row['subscription_plans'] is Map<String, dynamic>
        ? row['subscription_plans'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return SubscriptionEntity(
      id: row['id']?.toString() ?? '',
      tenantId: row['tenant_id']?.toString() ?? tenantId,
      planId: row['plan_id']?.toString() ?? '',
      planName: planMap['name']?.toString() ?? 'Basic',
      planPrice: (planMap['price'] as num?)?.toDouble() ?? 50000,
      maxMonthlyQueues: (planMap['max_monthly_queues'] as num?)?.toInt() ?? 300,
      maxDevices: (planMap['max_devices'] as num?)?.toInt() ?? 1,
      hasPrinterSupport: planMap['has_printer_support'] as bool? ?? false,
      hasWaGateway: planMap['has_wa_gateway'] as bool? ?? false,
      status: row['status']?.toString() ?? 'trial',
      startsAt: DateTime.tryParse(row['starts_at']?.toString() ?? '') ?? now,
      endsAt: DateTime.tryParse(row['ends_at']?.toString() ?? '') ?? now,
      quotaResetAt: DateTime.tryParse(row['quota_reset_at']?.toString() ?? ''),
      paymentProofUrl: row['payment_proof_url']?.toString(),
      rejectionReason: row['rejection_reason']?.toString(),
      notes: row['notes']?.toString(),
      usedMonthlyQueues: usedMonthlyQueues,
    );
  }

  Future<SubscriptionEntity?> getTenantSubscription(String tenantId) async {
    try {
      final rows = await _client
          .from('tenant_subscriptions')
          .select('*, subscription_plans(*)')
          .eq('tenant_id', tenantId)
          .order('created_at', ascending: false);

      final list = (rows as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      if (list.isEmpty) return null;

      // Utamakan baris aktif/trial yang masih berlaku untuk status kuota jika pengajuan terbaru masih pending/rejected
      final latestRow = list.first;
      Map<String, dynamic> effectiveRow = latestRow;
      final latestStatus = latestRow['status']?.toString() ?? '';
      if (latestStatus == 'pending_verification' ||
          latestStatus == 'pending_approval' ||
          latestStatus == 'rejected') {
        final nowUtc = DateTime.now().toUtc();
        for (final r in list) {
          final st = r['status']?.toString() ?? '';
          final ends = DateTime.tryParse(r['ends_at']?.toString() ?? '');
          if ((st == 'active' || st == 'trial') &&
              ends != null &&
              ends.toUtc().isAfter(nowUtc)) {
            effectiveRow = r;
            break;
          }
        }
      }

      final now = DateTime.now();
      final monthStart = DateTime(now.year, now.month, 1);
      final monthStartDb = DateFormatter.formatDbDate(monthStart);
      final quotaResetAt = DateTime.tryParse(
        effectiveRow['quota_reset_at']?.toString() ?? '',
      );

      var queueQuery = _client
          .from('queues')
          .select('id')
          .eq('tenant_id', tenantId)
          .gte('queue_date', monthStartDb);

      if (quotaResetAt != null &&
          quotaResetAt.toUtc().isAfter(monthStart.toUtc())) {
        queueQuery = queueQuery.gte(
          'created_at',
          quotaResetAt.toUtc().toIso8601String(),
        );
      }

      final monthQueues = await queueQuery;
      return _mapSubscriptionRow(
        effectiveRow,
        tenantId: tenantId,
        usedMonthlyQueues: (monthQueues as List).length,
      );
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memuat langganan toko: ${e.message}');
    }
  }

  Future<List<SubscriptionEntity>> getSubscriptionHistory(
    String tenantId,
  ) async {
    try {
      final rows = await _client
          .from('tenant_subscriptions')
          .select('*, subscription_plans(*)')
          .eq('tenant_id', tenantId)
          .order('updated_at', ascending: false)
          .order('created_at', ascending: false);

      return (rows as List)
          .map(
            (e) => _mapSubscriptionRow(
              Map<String, dynamic>.from(e as Map),
              tenantId: tenantId,
              usedMonthlyQueues: 0,
            ),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw ServerAppException(
        'Gagal memuat riwayat pengajuan langganan: ${e.message}',
      );
    }
  }

  Future<String> _uploadProofImage({
    required String tenantId,
    required Uint8List imageBytes,
    required String fileName,
  }) async {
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
    final storagePath =
        '$tenantId/${DateTime.now().millisecondsSinceEpoch}.$ext';

    // Utamakan bucket 'payment_proofs' sesuai spesifikasi, fallback ke 'payment-proofs'
    for (final bucket in const ['payment_proofs', 'payment-proofs']) {
      try {
        await _client.storage.from(bucket).uploadBinary(
              storagePath,
              imageBytes,
              fileOptions: FileOptions(
                upsert: true,
                contentType: contentType,
              ),
            );
        return _client.storage.from(bucket).getPublicUrl(storagePath);
      } catch (_) {
        // Coba bucket fallback berikutnya
      }
    }

    // Fallback aman ke data URI jika bucket storage belum dibuat
    return 'data:image/$ext;base64,${base64Encode(imageBytes)}';
  }

  Future<void> submitPaymentProof({
    required String tenantId,
    required String planId,
    required Uint8List imageBytes,
    required String fileName,
  }) async {
    if (imageBytes.lengthInBytes > 5 * 1024 * 1024) {
      throw const ValidationAppException(
        'Ukuran gambar bukti transfer maksimal 5 MB.',
      );
    }

    try {
      final proofUrl = await _uploadProofImage(
        tenantId: tenantId,
        imageBytes: imageBytes,
        fileName: fileName,
      );

      final nowIso = DateTime.now().toUtc().toIso8601String();
      try {
        // Buat baris pengajuan baru agar riwayat pengajuan (termasuk alasan penolakan lama) tetap tersimpan
        await _client.from('tenant_subscriptions').insert({
          'tenant_id': tenantId,
          'plan_id': planId,
          'status': 'pending_verification',
          'starts_at': nowIso,
          'ends_at': nowIso,
          'payment_proof_url': proofUrl,
          'rejection_reason': null,
          'notes': null,
        });
      } on PostgrestException {
        // Fallback update bila RLS insert belum aktif pada instans lama
        final existing = await _client
            .from('tenant_subscriptions')
            .select('id')
            .eq('tenant_id', tenantId)
            .order('created_at', ascending: false)
            .limit(1)
            .maybeSingle();

        if (existing != null) {
          await _client.from('tenant_subscriptions').update({
            'plan_id': planId,
            'status': 'pending_verification',
            'payment_proof_url': proofUrl,
            'rejection_reason': null,
            'notes': null,
            'updated_at': nowIso,
          }).eq('id', existing['id'].toString());
        } else {
          rethrow;
        }
      }
    } on PostgrestException catch (e) {
      throw ServerAppException(
        'Gagal mengunggah bukti pembayaran: ${e.message}',
      );
    }
  }
}
