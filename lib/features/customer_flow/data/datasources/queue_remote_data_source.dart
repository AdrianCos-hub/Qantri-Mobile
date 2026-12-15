import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../models/queue_ticket_model.dart';
import '../models/tenant_model.dart';

class QueueRemoteDataSource {
  final SupabaseClient _client;

  QueueRemoteDataSource({SupabaseClient? client})
      : _client = client ?? SupabaseService.instance.client;

  Future<List<TenantModel>> getActiveTenants() async {
    try {
      final rows = await _client
          .from('tenants')
          .select('id, name, slug, business_type, logo_url, phone, address, is_active')
          .eq('is_active', true)
          .order('created_at', ascending: false);

      return (rows as List)
          .map((e) => TenantModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memuat daftar merchant: ${e.message}');
    }
  }

  Future<TenantModel> getTenantBySlug(String slug) async {
    try {
      final tenantRow = await _client
          .from('tenants')
          .select('id, name, slug, business_type, logo_url, phone, address, is_active')
          .eq('slug', slug.trim())
          .eq('is_active', true)
          .maybeSingle();

      if (tenantRow == null) {
        throw const ServerAppException(
          'Merchant tidak ditemukan atau sedang nonaktif.',
        );
      }

      final tenantId = tenantRow['id'].toString();

      final servicesRows = await _client
          .from('services')
          .select('id, tenant_id, name, duration_minutes, price, is_active')
          .eq('tenant_id', tenantId)
          .eq('is_active', true)
          .order('name', ascending: true);

      final hoursRows = await _client
          .from('operating_hours')
          .select('id, tenant_id, day_of_week, open_time, close_time, cutoff_time, is_closed')
          .eq('tenant_id', tenantId)
          .order('day_of_week', ascending: true);

      // Subscription quota check (opsional jika RLS mengizinkan atau menggunakan default)
      String? subStatus;
      String? planName;
      DateTime? subEndsAt;
      int? maxMonthly;
      int usedMonthly = 0;

      try {
        DateTime? quotaResetAt;
        final subRow = await _client
            .from('tenant_subscriptions')
            .select(
              'status, ends_at, quota_reset_at, subscription_plans(name, max_monthly_queues)',
            )
            .eq('tenant_id', tenantId)
            .order('created_at', ascending: false)
            .limit(1)
            .maybeSingle();

        if (subRow != null) {
          subStatus = subRow['status']?.toString();
          subEndsAt = DateTime.tryParse(subRow['ends_at']?.toString() ?? '');
          quotaResetAt =
              DateTime.tryParse(subRow['quota_reset_at']?.toString() ?? '');
          final planMap = subRow['subscription_plans'];
          if (planMap is Map) {
            planName = planMap['name']?.toString();
            maxMonthly = (planMap['max_monthly_queues'] as num?)?.toInt();
          }
        }

        final now = DateTime.now();
        final monthStart = DateTime(now.year, now.month, 1);
        final monthStartDb = DateFormatter.formatDbDate(monthStart);
        var query = _client
            .from('queues')
            .select('id')
            .eq('tenant_id', tenantId)
            .gte('queue_date', monthStartDb);
        if (quotaResetAt != null && quotaResetAt.isAfter(monthStart.toUtc())) {
          query = query.gte('created_at', quotaResetAt.toUtc().toIso8601String());
        }
        final countRes = await query;
        usedMonthly = (countRes as List).length;
      } catch (_) {
        // Jika kebijakan RLS tidak membuka tabel subscription untuk pelanggan publik,
        // tetap tampilkan toko namun biarkan DB trigger/policy memvalidasi di backend.
      }

      return TenantModel.fromJson(
        tenantRow,
        services: (servicesRows as List)
            .map((e) => ServiceModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        operatingHours: (hoursRows as List)
            .map((e) =>
                OperatingHourModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        subscriptionStatus: subStatus,
        subscriptionPlanName: planName,
        subscriptionEndsAt: subEndsAt,
        maxMonthlyQueues: maxMonthly,
        usedMonthlyQueues: usedMonthly,
      );
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memuat detail toko: ${e.message}');
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerAppException('Gagal memuat detail toko: $e');
    }
  }

  Future<List<QueueTicketModel>> getCustomerActiveTicketsToday(
    String customerId,
  ) async {
    try {
      final today = DateFormatter.formatDbDate(DateTime.now());
      final rows = await _client
          .from('queues')
          .select('*, services(name), tenants(name, slug)')
          .eq('customer_id', customerId)
          .eq('queue_date', today)
          .inFilter('status', ['waiting', 'calling', 'called', 'serving'])
          .order('created_at', ascending: false);

      return (rows as List)
          .map((e) =>
              QueueTicketModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memuat tiket aktif: ${e.message}');
    }
  }

  Future<List<QueueTicketModel>> getCustomerQueueHistory(
    String customerId,
  ) async {
    try {
      final rows = await _client
          .from('queues')
          .select('*, services(name), tenants(name, slug)')
          .eq('customer_id', customerId)
          .inFilter('status', ['completed', 'skipped', 'cancelled'])
          .order('created_at', ascending: false)
          .limit(50);

      return (rows as List)
          .map((e) =>
              QueueTicketModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memuat riwayat antrean: ${e.message}');
    }
  }

  Future<QueueTicketModel?> getActiveTicketForTenant({
    required String customerId,
    required String tenantId,
    required String queueDate,
  }) async {
    try {
      final row = await _client
          .from('queues')
          .select('*, services(name), tenants(name, slug)')
          .eq('customer_id', customerId)
          .eq('tenant_id', tenantId)
          .eq('queue_date', queueDate)
          .inFilter('status', ['waiting', 'calling', 'called', 'serving'])
          .maybeSingle();

      if (row == null) return null;
      return QueueTicketModel.fromJson(row);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memeriksa tiket aktif: ${e.message}');
    }
  }

  Future<QueueTicketModel> takeQueueTicket({
    required String tenantId,
    required String customerId,
    required String serviceId,
    required String customerName,
    required String customerPhone,
    required String type,
    DateTime? bookingTime,
  }) async {
    try {
      final targetDate = bookingTime != null
          ? DateFormatter.formatDbDate(bookingTime)
          : DateFormatter.formatDbDate(DateTime.now());

      // 1. Cek aturan anti-spam: 1 akun = 1 antrean aktif pada tenant & tanggal sama
      final existing = await getActiveTicketForTenant(
        customerId: customerId,
        tenantId: tenantId,
        queueDate: targetDate,
      );
      if (existing != null) {
        throw const ValidationAppException(
          'Anda sudah memiliki antrean aktif di toko ini untuk tanggal tersebut.',
        );
      }

      // 2. Insert ke public.queues (queue_number: 0 agar trigger trg_set_queue_number mengisi otomatis)
      final payload = {
        'tenant_id': tenantId,
        'customer_id': customerId,
        'service_id': serviceId,
        'customer_name': customerName.trim(),
        'customer_phone': customerPhone.trim().isEmpty ? '-' : customerPhone.trim(),
        'queue_number': 0,
        'queue_date': targetDate,
        'type': type,
        if (bookingTime != null) 'booking_time': bookingTime.toUtc().toIso8601String(),
        'status': 'waiting',
      };

      final inserted = await _client
          .from('queues')
          .insert(payload)
          .select('*, services(name), tenants(name, slug)')
          .single();

      return QueueTicketModel.fromJson(inserted);
    } on PostgrestException catch (e) {
      throw ServerAppException(e.message);
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerAppException('Gagal mengambil antrean: $e');
    }
  }

  Future<QueueTicketModel> getTicketById(String queueId) async {
    try {
      final row = await _client
          .from('queues')
          .select('*, services(name), tenants(name, slug)')
          .eq('id', queueId)
          .single();
      return QueueTicketModel.fromJson(row);
    } on PostgrestException catch (e) {
      throw ServerAppException('Tiket antrean tidak ditemukan: ${e.message}');
    }
  }

  Stream<List<QueueTicketModel>> streamTenantQueuesToday(
    String tenantId,
    String queueDate,
  ) {
    return _client
        .from('queues')
        .stream(primaryKey: ['id'])
        .eq('tenant_id', tenantId)
        .map((rows) {
          final filtered = rows
              .where((r) => r['queue_date']?.toString() == queueDate)
              .map((r) => QueueTicketModel.fromJson(Map<String, dynamic>.from(r)))
              .toList();
          filtered.sort((a, b) => a.queueNumber.compareTo(b.queueNumber));
          return filtered;
        });
  }

  Future<void> cancelTicket(String queueId) async {
    try {
      await _client
          .from('queues')
          .update({'status': 'cancelled'})
          .eq('id', queueId);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal membatalkan antrean: ${e.message}');
    }
  }
}
