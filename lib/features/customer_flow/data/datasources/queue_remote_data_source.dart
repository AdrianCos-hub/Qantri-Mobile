import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/errors/exceptions.dart';
import '../models/queue_ticket_model.dart';
import '../models/tenant_model.dart';

abstract class QueueRemoteDataSource {
  Future<TenantModel?> getTenantBySlug(String slug);

  Future<QueueTicketModel> takeLiveQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
    String? fcmToken,
  });

  Future<QueueTicketModel> bookQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    required DateTime bookingTime,
    String? serviceId,
    String? fcmToken,
  });

  Future<QueueTicketModel?> getActiveUserQueue(String tenantId);
  Stream<QueueTicketModel?> streamLiveTicket(String queueId);
  Stream<List<QueueTicketModel>> streamTenantActiveQueues(String tenantId);
  Future<void> cancelQueue(String queueId);
}

class QueueRemoteDataSourceImpl implements QueueRemoteDataSource {
  final SupabaseClient supabaseClient;

  QueueRemoteDataSourceImpl(this.supabaseClient);

  TenantModel _getDemoTenant(String slug) {
    return TenantModel(
      id: '00000000-0000-0000-0000-000000000001',
      name: 'Barber Barokah Premium',
      slug: slug,
      businessType: 'Barbershop & Grooming',
      phone: '0812-3456-7890',
      address: 'Jl. Merdeka No. 45, Jakarta Selatan',
      isActive: true,
      operatingHours: [
        for (int i = 1; i <= 7; i++)
          OperatingHourModel(
            dayOfWeek: i,
            openTime: '08:00:00',
            closeTime: '22:00:00',
            cutoffTime: '21:30:00',
            isClosed: false,
          ),
      ],
      services: [
        const ServiceModel(
          id: 'srv-001',
          tenantId: '00000000-0000-0000-0000-000000000001',
          name: 'Gentleman Haircut & Styling',
          durationMinutes: 30,
          price: 45000,
          isActive: true,
        ),
        const ServiceModel(
          id: 'srv-002',
          tenantId: '00000000-0000-0000-0000-000000000001',
          name: 'Beard Trim & Hot Towel Shave',
          durationMinutes: 20,
          price: 25000,
          isActive: true,
        ),
        const ServiceModel(
          id: 'srv-003',
          tenantId: '00000000-0000-0000-0000-000000000001',
          name: 'Full Treatment (Potong + Cuci + Creambath)',
          durationMinutes: 45,
          price: 75000,
          isActive: true,
        ),
      ],
    );
  }

  @override
  Future<TenantModel?> getTenantBySlug(String slug) async {
    try {
      final response = await supabaseClient
          .from('tenants')
          .select('*, operating_hours(*), services(*)')
          .eq('slug', slug)
          .eq('is_active', true)
          .maybeSingle();

      if (response == null) {
        if (slug == 'demo-barber' || slug == 'barber-barokah') {
          return _getDemoTenant(slug);
        }
        return null;
      }
      return TenantModel.fromJson(response);
    } catch (_) {
      // Fallback untuk mode demo atau koneksi offline
      if (slug == 'demo-barber' || slug == 'barber-barokah') {
        return _getDemoTenant(slug);
      }
      return null;
    }
  }

  @override
  Future<QueueTicketModel> takeLiveQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    String? serviceId,
    String? fcmToken,
  }) async {
    final currentUserId = supabaseClient.auth.currentUser?.id;
    final today = DateTime.now().toIso8601String().substring(0, 10);

    try {
      final response = await supabaseClient
          .from('queues')
          .insert({
            'tenant_id': tenantId,
            'customer_id': currentUserId,
            'service_id': serviceId,
            'customer_name': customerName,
            'customer_phone': customerPhone,
            'fcm_token': fcmToken,
            'queue_date': today,
            'type': 'live',
            'status': 'waiting',
          })
          .select()
          .single();

      return QueueTicketModel.fromJson(response);
    } on PostgrestException catch (e) {
      if (e.code == 'P0001' || e.message.contains('sudah memiliki antrean aktif')) {
        throw const AntiSpamException();
      }
      throw ServerException(e.message);
    } catch (e) {
      // Mock ticket jika berada dalam tenant demo
      if (tenantId == '00000000-0000-0000-0000-000000000001') {
        return QueueTicketModel(
          id: 'mock-ticket-${DateTime.now().millisecondsSinceEpoch}',
          tenantId: tenantId,
          customerId: currentUserId,
          serviceId: serviceId,
          customerName: customerName,
          customerPhone: customerPhone,
          queueNumber: 12,
          queueDate: DateTime.now(),
          type: 'live',
          status: 'waiting',
          recallCount: 0,
          createdAt: DateTime.now(),
        );
      }
      throw ServerException(e.toString());
    }
  }

  @override
  Future<QueueTicketModel> bookQueue({
    required String tenantId,
    required String customerName,
    required String customerPhone,
    required DateTime bookingTime,
    String? serviceId,
    String? fcmToken,
  }) async {
    final currentUserId = supabaseClient.auth.currentUser?.id;
    final bookingDate = bookingTime.toIso8601String().substring(0, 10);

    try {
      final response = await supabaseClient
          .from('queues')
          .insert({
            'tenant_id': tenantId,
            'customer_id': currentUserId,
            'service_id': serviceId,
            'customer_name': customerName,
            'customer_phone': customerPhone,
            'fcm_token': fcmToken,
            'queue_date': bookingDate,
            'booking_time': bookingTime.toIso8601String(),
            'type': 'booking',
            'status': 'waiting',
          })
          .select()
          .single();

      return QueueTicketModel.fromJson(response);
    } catch (e) {
      if (tenantId == '00000000-0000-0000-0000-000000000001') {
        return QueueTicketModel(
          id: 'mock-booking-${DateTime.now().millisecondsSinceEpoch}',
          tenantId: tenantId,
          customerId: currentUserId,
          serviceId: serviceId,
          customerName: customerName,
          customerPhone: customerPhone,
          queueNumber: 15,
          queueDate: bookingTime,
          bookingTime: bookingTime,
          type: 'booking',
          status: 'waiting',
          recallCount: 0,
          createdAt: DateTime.now(),
        );
      }
      throw ServerException(e.toString());
    }
  }

  @override
  Future<QueueTicketModel?> getActiveUserQueue(String tenantId) async {
    final currentUserId = supabaseClient.auth.currentUser?.id;
    if (currentUserId == null) return null;

    final today = DateTime.now().toIso8601String().substring(0, 10);

    try {
      final response = await supabaseClient
          .from('queues')
          .select()
          .eq('tenant_id', tenantId)
          .eq('customer_id', currentUserId)
          .eq('queue_date', today)
          .filter('status', 'in', ['waiting', 'calling', 'serving'])
          .maybeSingle();

      if (response == null) return null;
      return QueueTicketModel.fromJson(response);
    } catch (_) {
      return null;
    }
  }

  @override
  Stream<QueueTicketModel?> streamLiveTicket(String queueId) {
    if (queueId.startsWith('mock-')) {
      return Stream.value(
        QueueTicketModel(
          id: queueId,
          tenantId: '00000000-0000-0000-0000-000000000001',
          customerName: 'Ahmad Fauzi (Demo)',
          customerPhone: '08123456789',
          queueNumber: 12,
          queueDate: DateTime.now(),
          type: 'live',
          status: 'waiting',
          recallCount: 0,
          createdAt: DateTime.now(),
        ),
      );
    }

    return supabaseClient
        .from('queues')
        .stream(primaryKey: ['id'])
        .eq('id', queueId)
        .map((records) => records.isNotEmpty
            ? QueueTicketModel.fromJson(records.first)
            : null);
  }

  @override
  Stream<List<QueueTicketModel>> streamTenantActiveQueues(String tenantId) {
    if (tenantId == '00000000-0000-0000-0000-000000000001') {
      return Stream.value([
        QueueTicketModel(
          id: 'active-mock-1',
          tenantId: tenantId,
          customerName: 'Budi Santoso',
          customerPhone: '0811111111',
          queueNumber: 9,
          queueDate: DateTime.now(),
          type: 'live',
          status: 'serving',
          recallCount: 0,
          createdAt: DateTime.now().subtract(const Duration(minutes: 25)),
        ),
        QueueTicketModel(
          id: 'active-mock-2',
          tenantId: tenantId,
          customerName: 'Dewi Lestari',
          customerPhone: '0822222222',
          queueNumber: 10,
          queueDate: DateTime.now(),
          type: 'live',
          status: 'waiting',
          recallCount: 0,
          createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
        ),
        QueueTicketModel(
          id: 'active-mock-3',
          tenantId: tenantId,
          customerName: 'Rian Pratama',
          customerPhone: '0833333333',
          queueNumber: 11,
          queueDate: DateTime.now(),
          type: 'live',
          status: 'waiting',
          recallCount: 0,
          createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
        ),
      ]);
    }

    return supabaseClient
        .from('queues')
        .stream(primaryKey: ['id'])
        .eq('tenant_id', tenantId)
        .map((records) => records
            .map((json) => QueueTicketModel.fromJson(json))
            .where((q) =>
                q.status == 'waiting' ||
                q.status == 'calling' ||
                q.status == 'serving')
            .toList());
  }

  @override
  Future<void> cancelQueue(String queueId) async {
    if (queueId.startsWith('mock-')) return;
    await supabaseClient
        .from('queues')
        .update({'status': 'cancelled'})
        .eq('id', queueId);
  }
}
