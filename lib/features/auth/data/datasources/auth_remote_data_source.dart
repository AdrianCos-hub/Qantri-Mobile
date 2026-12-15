import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/services/supabase_service.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/user_model.dart';

class AuthRemoteDataSource {
  final SupabaseClient _client;

  AuthRemoteDataSource({SupabaseClient? client})
      : _client = client ?? SupabaseService.instance.client;

  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

  Future<UserModel?> getCurrentUserProfile() async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) return null;
    return fetchOrSyncProfile(authUser);
  }

  String _slugify(String raw) {
    final base = raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (base.isEmpty) return 'toko-qantri';
    return base.length > 72 ? base.substring(0, 72) : base;
  }

  Future<String> _generateUniqueSlug(String storeName) async {
    final base = _slugify(storeName);
    var candidate = base;
    final rng = Random.secure();

    for (var attempt = 0; attempt < 6; attempt++) {
      final existing = await _client
          .from('tenants')
          .select('id')
          .eq('slug', candidate)
          .maybeSingle();
      if (existing == null) return candidate;
      final suffix = List.generate(
        4,
        (_) => rng.nextInt(16).toRadixString(16),
      ).join();
      candidate = '$base-$suffix';
    }
    return '$base-${DateTime.now().millisecondsSinceEpoch % 100000}';
  }

  Future<String> _provisionTenantForAdmin({
    required String userId,
    required String storeName,
    String? storePhone,
    String businessType = 'Umum',
  }) async {
    final trimmedName = storeName.trim();
    final trimmedPhone = storePhone?.trim();
    final trimmedType =
        businessType.trim().isEmpty ? 'Umum' : businessType.trim();

    // 1. Utamakan RPC atomik SECURITY DEFINER di Supabase jika sudah dimigrasi
    try {
      final rpcResult = await _client.rpc(
        'fn_onboard_merchant_admin',
        params: {
          'p_store_name': trimmedName,
          'p_store_phone': trimmedPhone,
          'p_business_type': trimmedType,
        },
      );
      if (rpcResult != null && rpcResult.toString().isNotEmpty) {
        return rpcResult.toString();
      }
    } catch (_) {
      // Lanjut ke alur client langsung jika RPC belum dijalankan di SQL Editor
    }

    // 2. Buat baris toko baru di public.tenants dengan slug unik otomatis
    final uniqueSlug = await _generateUniqueSlug(trimmedName);
    final tenantRow = await _client
        .from('tenants')
        .insert({
          'name': trimmedName,
          'slug': uniqueSlug,
          'business_type': trimmedType,
          if (trimmedPhone != null && trimmedPhone.isNotEmpty)
            'phone': trimmedPhone,
          'is_active': true,
        })
        .select('id')
        .single();

    final tenantId = tenantRow['id'].toString();

    // 3. Kaitkan tenant_id & nomor telepon pada tabel public.profiles
    await _client.from('profiles').update({
      'role': 'admin',
      'tenant_id': tenantId,
      if (trimmedPhone != null && trimmedPhone.isNotEmpty)
        'phone': trimmedPhone,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', userId);

    // 4. Buat 7 hari jam operasional default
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

    // 5. Buat langganan awal status 'trial' 7 hari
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
  }

  Future<UserModel> fetchOrSyncProfile(
    User authUser, {
    String? requestedSignUpRole,
    String? requestedFullName,
    String? requestedStoreName,
    String? requestedStorePhone,
    String? requestedBusinessType,
  }) async {
    try {
      Map<String, dynamic>? row = await _client
          .from('profiles')
          .select('id, email, full_name, phone, avatar_url, role, tenant_id')
          .eq('id', authUser.id)
          .maybeSingle();

      final meta = authUser.userMetadata ?? const <String, dynamic>{};
      final metaFullName = requestedFullName ??
          meta['full_name']?.toString() ??
          meta['name']?.toString();
      final metaAvatar =
          meta['avatar_url']?.toString() ?? meta['picture']?.toString();
      final metaStoreName =
          requestedStoreName ?? meta['store_name']?.toString();
      final metaStorePhone =
          requestedStorePhone ?? meta['store_phone']?.toString();
      final metaBusinessType =
          requestedBusinessType ?? meta['business_type']?.toString() ?? 'Umum';

      // Hanya role 'customer' atau 'admin' yang boleh berasal dari pendaftaran klien.
      final safeMetaRole =
          (requestedSignUpRole ?? meta['role']?.toString()) == 'admin'
              ? 'admin'
              : 'customer';

      if (row == null) {
        final insertPayload = {
          'id': authUser.id,
          'email': authUser.email,
          'full_name': metaFullName ?? '',
          if (metaStorePhone != null && metaStorePhone.trim().isNotEmpty)
            'phone': metaStorePhone.trim(),
          'avatar_url': metaAvatar ?? '',
          'role': safeMetaRole,
        };
        row = await _client
            .from('profiles')
            .upsert(insertPayload)
            .select('id, email, full_name, phone, avatar_url, role, tenant_id')
            .single();
      } else if (safeMetaRole == 'admin' &&
          row['role']?.toString() == 'customer') {
        row = await _client
            .from('profiles')
            .update({
              'role': 'admin',
              if (metaFullName != null && metaFullName.isNotEmpty)
                'full_name': metaFullName,
              if (metaStorePhone != null && metaStorePhone.trim().isNotEmpty)
                'phone': metaStorePhone.trim(),
            })
            .eq('id', authUser.id)
            .select('id, email, full_name, phone, avatar_url, role, tenant_id')
            .single();
      }

      // Jika akun admin baru belum tertaut ke tenant tetapi punya nama toko, buatkan otomatis
      final currentRole = row['role']?.toString() ?? 'customer';
      final currentTenantId = row['tenant_id']?.toString();
      if (currentRole == 'admin' &&
          (currentTenantId == null || currentTenantId.isEmpty) &&
          metaStoreName != null &&
          metaStoreName.trim().length >= 2) {
        await _provisionTenantForAdmin(
          userId: authUser.id,
          storeName: metaStoreName,
          storePhone: metaStorePhone,
          businessType: metaBusinessType,
        );
        row = await _client
            .from('profiles')
            .select('id, email, full_name, phone, avatar_url, role, tenant_id')
            .eq('id', authUser.id)
            .single();
      }

      return UserModel.fromJson(row);
    } on PostgrestException catch (e) {
      throw ServerAppException('Gagal memuat profil pengguna: ${e.message}');
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerAppException('Gagal memuat profil pengguna: $e');
    }
  }

  Future<UserModel> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthAppException('Login gagal. Periksa kembali akun Anda.');
      }
      return await fetchOrSyncProfile(user);
    } on AuthException catch (e) {
      throw AuthAppException(e.message, code: e.statusCode);
    } catch (e) {
      if (e is AppException) rethrow;
      throw AuthAppException('Gagal masuk dengan email: $e');
    }
  }

  Future<SignUpOutcome> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required String role,
    String? storeName,
    String? storePhone,
    String? businessType,
  }) async {
    final safeRole = role == 'admin' ? 'admin' : 'customer';
    final cleanStoreName = storeName?.trim();
    final cleanStorePhone = storePhone?.trim();
    final cleanBusinessType = businessType?.trim();

    if (safeRole == 'admin') {
      if (cleanStoreName == null || cleanStoreName.length < 2) {
        throw const ValidationAppException(
          'Nama Toko / Usaha minimal 2 karakter.',
        );
      }
      if (cleanStorePhone == null || cleanStorePhone.length < 8) {
        throw const ValidationAppException(
          'Nomor WhatsApp Toko wajib diisi (minimal 8 digit).',
        );
      }
    }

    try {
      final response = await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'full_name': fullName.trim(),
          'role': safeRole,
          if (safeRole == 'admin' && cleanStoreName != null)
            'store_name': cleanStoreName,
          if (safeRole == 'admin' && cleanStorePhone != null)
            'store_phone': cleanStorePhone,
          if (safeRole == 'admin' &&
              cleanBusinessType != null &&
              cleanBusinessType.isNotEmpty)
            'business_type': cleanBusinessType,
        },
      );

      final user = response.user;
      if (user == null) {
        throw const AuthAppException('Registrasi gagal diproses.');
      }

      if (response.session == null) {
        return const SignUpOutcome(
          user: null,
          requiresEmailConfirmation: true,
        );
      }

      final profile = await fetchOrSyncProfile(
        user,
        requestedSignUpRole: safeRole,
        requestedFullName: fullName.trim(),
        requestedStoreName: cleanStoreName,
        requestedStorePhone: cleanStorePhone,
        requestedBusinessType: cleanBusinessType,
      );

      return SignUpOutcome(
        user: profile,
        requiresEmailConfirmation: false,
      );
    } on AuthException catch (e) {
      throw AuthAppException(e.message, code: e.statusCode);
    } catch (e) {
      if (e is AppException) rethrow;
      throw AuthAppException('Gagal mendaftar: $e');
    }
  }

  Future<UserModel?> signInWithGoogle() async {
    try {
      if (kIsWeb || AppConstants.googleWebClientId.isEmpty) {
        final started = await _client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: kIsWeb ? Uri.base.origin : null,
        );
        if (!started) {
          throw const AuthAppException(
            'Tidak dapat memulai proses login Google OAuth.',
          );
        }
        return null;
      }

      final googleSignIn = GoogleSignIn(
        serverClientId: AppConstants.googleWebClientId,
      );
      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        throw const AuthAppException('Login Google dibatalkan.');
      }

      final googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      final accessToken = googleAuth.accessToken;
      if (idToken == null) {
        throw const AuthAppException('ID Token Google tidak tersedia.');
      }

      final response = await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthAppException('Autentikasi Google gagal.');
      }
      return await fetchOrSyncProfile(user);
    } on AuthException catch (e) {
      throw AuthAppException(e.message, code: e.statusCode);
    } catch (e) {
      if (e is AppException) rethrow;
      throw AuthAppException('Gagal masuk dengan Google: $e');
    }
  }

  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
      if (!kIsWeb && AppConstants.googleWebClientId.isNotEmpty) {
        await GoogleSignIn().signOut();
      }
    } catch (e) {
      throw AuthAppException('Gagal keluar dari sesi: $e');
    }
  }
}
