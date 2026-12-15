import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/services/supabase_service.dart';
import '../../domain/entities/admin_service_entity.dart';
import '../../domain/entities/admin_store_settings_entity.dart';

class AdminMerchantDataSource {
  final SupabaseClient _client;

  AdminMerchantDataSource({SupabaseClient? client})
      : _client = client ?? SupabaseService.instance.client;

  Future<AdminStoreSettingsEntity> getStoreSettings(String tenantId) async {
    try {
      final tenantRow = await _client
          .from('tenants')
          .select('id, name, slug, business_type, phone, address, is_active')
          .eq('id', tenantId)
          .single();

      final hoursRows = await _client
          .from('operating_hours')
          .select(
            'id, tenant_id, day_of_week, open_time, close_time, cutoff_time, is_closed',
          )
          .eq('tenant_id', tenantId)
          .order('day_of_week', ascending: true);

      return AdminStoreSettingsEntity(
        id: tenantRow['id'].toString(),
        name: tenantRow['name']?.toString() ?? '',
        slug: tenantRow['slug']?.toString() ?? '',
        businessType: tenantRow['business_type']?.toString() ?? 'Umum',
        phone: tenantRow['phone']?.toString(),
        address: tenantRow['address']?.toString(),
        isActive: tenantRow['is_active'] as bool? ?? true,
        operatingHours: (hoursRows as List)
            .map(
              (e) => AdminOperatingHourEntity.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList(),
      );
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memuat pengaturan toko: ${e.message}');
    }
  }

  Future<void> updateTenantInfo({
    required String tenantId,
    required String name,
    required String businessType,
    String? phone,
    String? address,
    bool? isActive,
  }) async {
    if (name.trim().length < 2) {
      throw const ValidationAppException('Nama toko minimal 2 karakter.');
    }
    try {
      await _client.from('tenants').update({
        'name': name.trim(),
        'business_type': businessType.trim().isEmpty
            ? 'Umum'
            : businessType.trim(),
        'phone': phone?.trim(),
        'address': address?.trim(),
        'is_active': ?isActive,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', tenantId);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memperbarui profil toko: ${e.message}');
    }
  }

  Future<void> toggleStoreOpen({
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
        'Gagal mengubah status buka/tutup toko: ${e.message}',
      );
    }
  }

  Future<void> upsertOperatingHour({
    required String tenantId,
    required int dayOfWeek,
    required String openTime,
    required String closeTime,
    required String cutoffTime,
    required bool isClosed,
  }) async {
    final hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
    if (!hhmm.hasMatch(openTime) ||
        !hhmm.hasMatch(closeTime) ||
        !hhmm.hasMatch(cutoffTime)) {
      throw const ValidationAppException(
        'Format jam wajib HH:MM (contoh: 08:00 atau 20:30).',
      );
    }
    try {
      await _client.from('operating_hours').upsert(
        {
          'tenant_id': tenantId,
          'day_of_week': dayOfWeek,
          'open_time': '$openTime:00',
          'close_time': '$closeTime:00',
          'cutoff_time': '$cutoffTime:00',
          'is_closed': isClosed,
        },
        onConflict: 'tenant_id,day_of_week',
      );
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal menyimpan jam operasional: ${e.message}');
    }
  }

  Future<List<AdminServiceEntity>> getServices(String tenantId) async {
    try {
      final rows = await _client
          .from('services')
          .select(
            'id, tenant_id, name, prefix_code, duration_minutes, price, is_active',
          )
          .eq('tenant_id', tenantId)
          .order('created_at', ascending: true);

      return (rows as List)
          .map(
            (e) => AdminServiceEntity.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memuat layanan: ${e.message}');
    }
  }

  String _sanitizePrefix(String prefixCode) {
    final cleaned = prefixCode
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (cleaned.isEmpty) return 'A';
    return cleaned.length > 3 ? cleaned.substring(0, 3) : cleaned;
  }

  Future<void> createService({
    required String tenantId,
    required String name,
    required String prefixCode,
    required int durationMinutes,
    required double price,
  }) async {
    if (name.trim().isEmpty) {
      throw const ValidationAppException('Nama layanan wajib diisi.');
    }
    if (durationMinutes <= 0 || price < 0) {
      throw const ValidationAppException(
        'Durasi dan harga layanan harus bernilai valid.',
      );
    }
    try {
      await _client.from('services').insert({
        'tenant_id': tenantId,
        'name': name.trim(),
        'prefix_code': _sanitizePrefix(prefixCode),
        'duration_minutes': durationMinutes,
        'price': price,
        'is_active': true,
      });
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal menambah layanan: ${e.message}');
    }
  }

  Future<void> updateService({
    required String serviceId,
    required String name,
    required String prefixCode,
    required int durationMinutes,
    required double price,
    required bool isActive,
  }) async {
    if (name.trim().isEmpty) {
      throw const ValidationAppException('Nama layanan wajib diisi.');
    }
    if (durationMinutes <= 0 || price < 0) {
      throw const ValidationAppException(
        'Durasi dan harga layanan harus bernilai valid.',
      );
    }
    try {
      await _client.from('services').update({
        'name': name.trim(),
        'prefix_code': _sanitizePrefix(prefixCode),
        'duration_minutes': durationMinutes,
        'price': price,
        'is_active': isActive,
      }).eq('id', serviceId);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memperbarui layanan: ${e.message}');
    }
  }

  Future<void> toggleServiceActive({
    required String serviceId,
    required bool isActive,
  }) async {
    try {
      await _client.from('services').update({
        'is_active': isActive,
      }).eq('id', serviceId);
    } on PostgrestException catch (e) {
      throw ServerAppException(
        'Gagal mengubah status aktif layanan: ${e.message}',
      );
    }
  }

  Future<void> deleteService(String serviceId) async {
    try {
      await _client.from('services').delete().eq('id', serviceId);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal menghapus layanan: ${e.message}');
    }
  }

  Future<String> setupNewTenantForAdmin({
    required String userId,
    required String name,
    required String slug,
    required String businessType,
    String? phone,
    String? address,
  }) async {
    try {
      final cleanSlugBase = slug
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9-]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      var cleanSlug =
          cleanSlugBase.isEmpty ? 'toko-qantri' : cleanSlugBase;

      final existing = await _client
          .from('tenants')
          .select('id')
          .eq('slug', cleanSlug)
          .maybeSingle();
      if (existing != null) {
        cleanSlug =
            '$cleanSlug-${DateTime.now().millisecondsSinceEpoch % 10000}';
      }

      final tenantRow = await _client
          .from('tenants')
          .insert({
            'name': name.trim(),
            'slug': cleanSlug,
            'business_type': businessType.trim(),
            'phone': phone?.trim(),
            'address': address?.trim(),
            'is_active': true,
          })
          .select('id')
          .single();

      final tenantId = tenantRow['id'].toString();

      await _client
          .from('profiles')
          .update({'tenant_id': tenantId})
          .eq('id', userId);

      final hours = List.generate(
        7,
        (i) => {
          'tenant_id': tenantId,
          'day_of_week': i + 1,
          'open_time': '08:00:00',
          'close_time': '21:00:00',
          'cutoff_time': '20:30:00',
          'is_closed': false,
        },
      );
      await _client.from('operating_hours').insert(hours);

      var planRow = await _client
          .from('subscription_plans')
          .select('id')
          .eq('name', 'Standard')
          .maybeSingle();

      planRow ??= await _client
          .from('subscription_plans')
          .select('id')
          .order('price', ascending: true)
          .limit(1)
          .maybeSingle();

      if (planRow != null) {
        final now = DateTime.now().toUtc();
        await _client.from('tenant_subscriptions').insert({
          'tenant_id': tenantId,
          'plan_id': planRow['id'].toString(),
          'status': 'trial',
          'starts_at': now.toIso8601String(),
          'ends_at': now.add(const Duration(days: 7)).toIso8601String(),
        });
      }

      return tenantId;
    } on PostgrestException catch (e) {
      throw ServerAppException(
        'Gagal mendaftarkan tenant baru (${e.message}). Pastikan migrasi SQL telah dijalankan.',
      );
    }
  }
}
