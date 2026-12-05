import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../models/user_model.dart';

abstract class AuthRemoteDataSource {
  Future<UserModel?> getCurrentUser();
  Future<UserModel?> signInWithGoogle();
  Future<UserModel> signInWithEmailPassword(String email, String password);
  Future<UserModel?> signUpCustomer({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  });
  Future<UserModel?> signUpPartnerMerchant({
    required String email,
    required String password,
    required String fullName,
    required String storeName,
    required String businessType,
    String? phone,
  });
  Future<String?> getActiveCustomerTicketId();
  Future<void> signOut();
  Stream<UserModel?> authStateChanges();
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final SupabaseClient supabaseClient;

  AuthRemoteDataSourceImpl(this.supabaseClient);

  @override
  Future<UserModel?> getCurrentUser() async {
    final user = supabaseClient.auth.currentUser;
    if (user == null) return null;

    final profile = await supabaseClient
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (profile == null) {
      return UserModel(
        id: user.id,
        email: user.email ?? '',
        fullName: (user.userMetadata?['full_name'] ?? '').toString(),
        phone: user.userMetadata?['phone']?.toString(),
        avatarUrl: user.userMetadata?['avatar_url']?.toString(),
        role: (user.userMetadata?['role'] ?? 'customer').toString(),
      );
    }
    return UserModel.fromJson(profile);
  }

  @override
  Future<UserModel?> signInWithGoogle() async {
    try {
      final webClientId = AppConstants.googleWebClientId;

      if (kIsWeb || webClientId.isEmpty || webClientId.contains('YOUR_GOOGLE')) {
        // Gunakan Supabase OAuth langsung (mendukung Web & Mobile tanpa konfigurasi Web Client ID lokal)
        await supabaseClient.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: kIsWeb ? null : 'io.supabase.qantri://login-callback/',
        );
        return await getCurrentUser();
      }

      final GoogleSignIn googleSignIn = GoogleSignIn(serverClientId: webClientId);
      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        throw const AppAuthException('Proses login Google dibatalkan.');
      }

      final googleAuth = await googleUser.authentication;
      final accessToken = googleAuth.accessToken;
      final idToken = googleAuth.idToken;

      if (idToken == null) {
        throw const AppAuthException('ID Token Google tidak ditemukan.');
      }

      final response = await supabaseClient.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );

      if (response.user == null) {
        throw const AppAuthException('Gagal membuat sesi Supabase.');
      }

      return await getCurrentUser();
    } on AuthException catch (e) {
      throw AppAuthException(e.message);
    } catch (e) {
      if (e is AppAuthException) rethrow;
      throw AppAuthException('Gagal masuk dengan Google: $e');
    }
  }

  @override
  Future<UserModel> signInWithEmailPassword(String email, String password) async {
    try {
      final response = await supabaseClient.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        throw const AppAuthException('User tidak ditemukan.');
      }
      final currentUser = await getCurrentUser();
      return currentUser ??
          UserModel(
            id: user.id,
            email: user.email ?? '',
            fullName: '',
            role: 'customer',
          );
    } on AuthException catch (e) {
      throw AppAuthException(e.message);
    } catch (e) {
      if (e is AppAuthException) rethrow;
      throw AppAuthException(e.toString());
    }
  }

  @override
  Future<UserModel?> signUpCustomer({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    try {
      final response = await supabaseClient.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'role': 'customer',
          'full_name': fullName.trim(),
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        },
      );

      final user = response.user;
      if (user == null) {
        throw const AppAuthException('Pendaftaran gagal. Silakan coba lagi.');
      }

      if (response.session == null) {
        // Email confirmation aktif di project Supabase
        return null;
      }

      // Beri jeda singkat agar trigger auth.users -> public.profiles selesai
      await Future.delayed(const Duration(milliseconds: 300));
      return await getCurrentUser();
    } on AuthException catch (e) {
      throw AppAuthException(e.message);
    } catch (e) {
      if (e is AppAuthException) rethrow;
      throw AppAuthException('Gagal mendaftar: $e');
    }
  }

  @override
  Future<UserModel?> signUpPartnerMerchant({
    required String email,
    required String password,
    required String fullName,
    required String storeName,
    required String businessType,
    String? phone,
  }) async {
    try {
      final response = await supabaseClient.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'role': 'admin',
          'full_name': fullName.trim(),
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        },
      );

      final user = response.user;
      if (user == null) {
        throw const AppAuthException('Pendaftaran mitra gagal.');
      }

      if (response.session == null) {
        // Membutuhkan verifikasi email terlebih dahulu
        return null;
      }

      // 1. Buat slug unik dari nama toko
      final cleanBase = storeName
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      final suffix = (1000 + Random().nextInt(9000)).toString();
      final slug = '${cleanBase.isEmpty ? 'toko' : cleanBase}-$suffix';

      // 2. Insert toko baru ke tabel public.tenants
      final tenantRes = await supabaseClient
          .from('tenants')
          .insert({
            'name': storeName.trim(),
            'slug': slug,
            'business_type': businessType,
            'phone': phone?.trim(),
            'is_active': true,
          })
          .select()
          .single();

      final tenantId = tenantRes['id'] as String;

      // 3. Hubungkan tenant_id dan role 'admin' pada public.profiles
      await Future.delayed(const Duration(milliseconds: 250));
      await supabaseClient.from('profiles').upsert({
        'id': user.id,
        'email': email.trim(),
        'full_name': fullName.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        'role': 'admin',
        'tenant_id': tenantId,
      });

      // 4. Buat jam operasional default (Senin-Minggu)
      final hoursPayload = [
        for (int day = 1; day <= 7; day++)
          {
            'tenant_id': tenantId,
            'day_of_week': day,
            'open_time': '08:00:00',
            'close_time': '21:00:00',
            'cutoff_time': '20:30:00',
            'is_closed': false,
          }
      ];
      await supabaseClient.from('operating_hours').insert(hoursPayload);

      // 5. Auto-assign paket Trial 7 hari (Paket Standard)
      final plans = await supabaseClient
          .from('subscription_plans')
          .select('id, name')
          .order('price', ascending: true);

      if ((plans as List).isNotEmpty) {
        final standardPlan = plans.firstWhere(
          (p) => (p['name'] ?? '').toString().toLowerCase() == 'standard',
          orElse: () => plans.first,
        );
        final now = DateTime.now().toUtc();
        await supabaseClient.from('tenant_subscriptions').insert({
          'tenant_id': tenantId,
          'plan_id': standardPlan['id'],
          'status': 'trial',
          'starts_at': now.toIso8601String(),
          'ends_at': now.add(const Duration(days: 7)).toIso8601String(),
        });
      }

      return await getCurrentUser();
    } on AuthException catch (e) {
      throw AppAuthException(e.message);
    } catch (e) {
      if (e is AppAuthException) rethrow;
      throw AppAuthException('Gagal mendaftarkan mitra toko: $e');
    }
  }

  @override
  Future<String?> getActiveCustomerTicketId() async {
    final user = supabaseClient.auth.currentUser;
    if (user == null) return null;

    final today = DateTime.now().toIso8601String().substring(0, 10);
    try {
      final res = await supabaseClient
          .from('queues')
          .select('id')
          .eq('customer_id', user.id)
          .eq('queue_date', today)
          .filter('status', 'in', ['waiting', 'calling', 'serving'])
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      return res?['id'] as String?;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    await supabaseClient.auth.signOut();
  }

  @override
  Stream<UserModel?> authStateChanges() {
    return supabaseClient.auth.onAuthStateChange.asyncMap((event) async {
      return await getCurrentUser();
    });
  }
}
