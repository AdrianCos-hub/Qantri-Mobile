import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/admin_service_entity.dart';
import '../../domain/entities/admin_store_settings_entity.dart';

class AdminMerchantDataSource {
  final SupabaseClient supabaseClient;

  AdminMerchantDataSource(this.supabaseClient);

  static bool _isUuid(String id) => RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(id);

  // Store fallback layanan per tenant
  static final Map<String, List<AdminServiceEntity>> _demoServicesByTenant = {};

  // Store fallback pengaturan toko per tenant
  static final Map<String, AdminStoreSettingsEntity> _demoSettingsByTenant = {};

  static List<AdminServiceEntity> _getOrCreateDemoServices(String tenantId) {
    return _demoServicesByTenant.putIfAbsent(
      tenantId,
      () => [
        AdminServiceEntity(
          id: 'srv-001',
          tenantId: tenantId,
          name: 'Gentleman Haircut & Styling',
          price: 45000,
          durationMinutes: 30,
          prefix: 'A',
          isActive: true,
        ),
        AdminServiceEntity(
          id: 'srv-002',
          tenantId: tenantId,
          name: 'Beard Trim & Hot Towel Shave',
          price: 25000,
          durationMinutes: 20,
          prefix: 'B',
          isActive: true,
        ),
        AdminServiceEntity(
          id: 'srv-003',
          tenantId: tenantId,
          name: 'Full Treatment (Potong + Cuci + Creambath)',
          price: 75000,
          durationMinutes: 45,
          prefix: 'C',
          isActive: true,
        ),
      ],
    );
  }

  static AdminStoreSettingsEntity _getOrCreateDemoSettings(String tenantId) {
    return _demoSettingsByTenant.putIfAbsent(
      tenantId,
      () => AdminStoreSettingsEntity(
        tenantId: tenantId,
        name: 'Barber Barokah Premium',
        slug: tenantId == '00000000-0000-0000-0000-000000000001' ? 'demo-barber' : tenantId,
        businessType: 'Barbershop & Grooming',
        phone: '0812-3456-7890',
        address: 'Jl. Merdeka No. 45, Jakarta Selatan',
        operatingHours: [
          for (int day = 1; day <= 7; day++)
            AdminOperatingHour(
              dayOfWeek: day,
              openTime: day == 7 ? '10:00' : '08:00',
              closeTime: '21:00',
              cutoffTime: '20:30',
              isClosed: false,
            ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SERVICES CRUD
  // ===========================================================================
  Future<List<AdminServiceEntity>> getServices(String tenantId) async {
    if (!_isUuid(tenantId)) {
      return List<AdminServiceEntity>.from(_getOrCreateDemoServices(tenantId));
    }

    try {
      final response = await supabaseClient
          .from('services')
          .select()
          .eq('tenant_id', tenantId)
          .order('created_at', ascending: true);

      final parsed = (response as List)
          .map((json) => AdminServiceEntity.fromJson(json))
          .toList();

      if (parsed.isEmpty) {
        return List<AdminServiceEntity>.from(_getOrCreateDemoServices(tenantId));
      }
      return parsed;
    } catch (_) {
      return List<AdminServiceEntity>.from(_getOrCreateDemoServices(tenantId));
    }
  }

  Future<AdminServiceEntity> addService(AdminServiceEntity service) async {
    final newLocal = service.copyWith(
      id: service.id.isEmpty ? 'srv-${DateTime.now().millisecondsSinceEpoch}' : service.id,
    );

    if (!_isUuid(service.tenantId)) {
      final list = _getOrCreateDemoServices(service.tenantId);
      list.add(newLocal);
      return newLocal;
    }

    try {
      final res = await supabaseClient
          .from('services')
          .insert({
            'tenant_id': service.tenantId,
            'name': service.name,
            'price': service.price,
            'duration_minutes': service.durationMinutes,
            'is_active': service.isActive,
          })
          .select()
          .single();
      return AdminServiceEntity.fromJson(res).copyWith(prefix: service.prefix);
    } catch (_) {
      final list = _getOrCreateDemoServices(service.tenantId);
      list.add(newLocal);
      return newLocal;
    }
  }

  Future<AdminServiceEntity> updateService(AdminServiceEntity service) async {
    final list = _getOrCreateDemoServices(service.tenantId);
    final idx = list.indexWhere((s) => s.id == service.id);
    if (idx != -1) {
      list[idx] = service;
    }

    if (!_isUuid(service.tenantId) || !_isUuid(service.id)) {
      return service;
    }

    try {
      final res = await supabaseClient
          .from('services')
          .update({
            'name': service.name,
            'price': service.price,
            'duration_minutes': service.durationMinutes,
            'is_active': service.isActive,
          })
          .eq('id', service.id)
          .select()
          .single();
      return AdminServiceEntity.fromJson(res).copyWith(prefix: service.prefix);
    } catch (_) {
      return service;
    }
  }

  Future<void> deleteService(String tenantId, String serviceId) async {
    final list = _getOrCreateDemoServices(tenantId);
    list.removeWhere((s) => s.id == serviceId);

    if (!_isUuid(tenantId) || !_isUuid(serviceId)) return;

    try {
      await supabaseClient.from('services').delete().eq('id', serviceId);
    } catch (_) {}
  }

  // ===========================================================================
  // STORE SETTINGS & OPERATING HOURS
  // ===========================================================================
  Future<AdminStoreSettingsEntity> getStoreSettings(String tenantId) async {
    if (!_isUuid(tenantId)) {
      return _getOrCreateDemoSettings(tenantId);
    }

    try {
      final res = await supabaseClient
          .from('tenants')
          .select('*, operating_hours(*)')
          .eq('id', tenantId)
          .maybeSingle();

      if (res == null) {
        return _getOrCreateDemoSettings(tenantId);
      }

      final hoursRaw = (res['operating_hours'] as List?) ?? [];
      final hours = hoursRaw.isNotEmpty
          ? hoursRaw.map((h) => AdminOperatingHour.fromJson(h)).toList()
          : _getOrCreateDemoSettings(tenantId).operatingHours;

      hours.sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));

      return AdminStoreSettingsEntity(
        tenantId: tenantId,
        name: (res['name'] ?? 'Toko Qantri').toString(),
        slug: (res['slug'] ?? tenantId).toString(),
        businessType: (res['business_type'] ?? 'Usaha Layanan').toString(),
        phone: res['phone'] as String?,
        address: res['address'] as String?,
        operatingHours: hours,
      );
    } catch (_) {
      return _getOrCreateDemoSettings(tenantId);
    }
  }

  Future<AdminStoreSettingsEntity> saveStoreSettings(AdminStoreSettingsEntity settings) async {
    _demoSettingsByTenant[settings.tenantId] = settings;

    if (!_isUuid(settings.tenantId)) {
      return settings;
    }

    try {
      await supabaseClient.from('tenants').update({
        'name': settings.name,
        'phone': settings.phone,
        'address': settings.address,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', settings.tenantId);

      for (final h in settings.operatingHours) {
        await supabaseClient.from('operating_hours').upsert({
          'tenant_id': settings.tenantId,
          'day_of_week': h.dayOfWeek,
          'open_time': '${h.openTime}:00',
          'close_time': '${h.closeTime}:00',
          'cutoff_time': '${h.cutoffTime}:00',
          'is_closed': h.isClosed,
        }, onConflict: 'tenant_id,day_of_week');
      }
    } catch (_) {}

    return settings;
  }
}
