import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/app_constants.dart';
import '../errors/exceptions.dart';

/// Provider Riverpod untuk mengakses instance SupabaseService
final supabaseServiceProvider = Provider<SupabaseService>((ref) {
  return SupabaseService.instance;
});

/// Service Wrapper utama untuk Supabase SDK di aplikasi Qantri
class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  /// Mengambil klien Supabase aktif
  SupabaseClient get client => Supabase.instance.client;

  /// Klien Auth Supabase
  GoTrueClient get auth => client.auth;

  /// User saat ini yang terautentikasi (atau null)
  User? get currentUser => auth.currentUser;

  /// Cek apakah user sedang login
  bool get isAuthenticated => currentUser != null;

  /// Stream perubahan state autentikasi (Signed in, Signed out, Token refreshed)
  Stream<AuthState> get authStateChanges => auth.onAuthStateChange;

  // ===========================================================================
  // 1. INISIALISASI SUPABASE
  // ===========================================================================
  static Future<void> initialize({
    String? url,
    String? anonKey,
  }) async {
    final supabaseUrl = url ?? AppConstants.supabaseUrl;
    final supabaseAnonKey = anonKey ?? AppConstants.supabaseAnonKey;

    try {
      await Supabase.initialize(
        url: supabaseUrl,
        // ignore: deprecated_member_use
        anonKey: supabaseAnonKey,
      );
      debugPrint('[SupabaseService] Berhasil terhubung ke Supabase: $supabaseUrl');
    } catch (e) {
      debugPrint('[SupabaseService] Peringatan inisialisasi: $e');
      rethrow;
    }
  }

  // ===========================================================================
  // 2. HELPER AUTENTIKASI: GOOGLE OAUTH
  // ===========================================================================
  Future<AuthResponse> signInWithGoogle({String? webClientId}) async {
    try {
      final clientId = webClientId ?? AppConstants.googleWebClientId;
      final GoogleSignIn googleSignIn = GoogleSignIn(
        serverClientId: clientId.isNotEmpty ? clientId : null,
      );

      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        throw const AppAuthException('Proses masuk dengan Google dibatalkan oleh pengguna.');
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final accessToken = googleAuth.accessToken;
      final idToken = googleAuth.idToken;

      if (idToken == null) {
        throw const AppAuthException('ID Token Google tidak ditemukan. Periksa konfigurasi SHA-1 atau Client ID.');
      }

      final response = await auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );

      return response;
    } on AuthException catch (e) {
      throw AppAuthException(e.message);
    } catch (e) {
      if (e is AppAuthException) rethrow;
      throw AppAuthException('Gagal masuk dengan Google: $e');
    }
  }

  // ===========================================================================
  // 3. HELPER AUTENTIKASI: EMAIL & PASSWORD
  // ===========================================================================
  Future<AuthResponse> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    try {
      final response = await auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      return response;
    } on AuthException catch (e) {
      throw AppAuthException(e.message);
    } catch (e) {
      throw AppAuthException('Gagal masuk: $e');
    }
  }

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    String? fullName,
    String? phone,
  }) async {
    try {
      final userData = <String, dynamic>{};
      if (fullName != null) userData['full_name'] = fullName;
      if (phone != null) userData['phone'] = phone;

      final response = await auth.signUp(
        email: email.trim(),
        password: password,
        data: userData.isNotEmpty ? userData : null,
      );
      return response;
    } on AuthException catch (e) {
      throw AppAuthException(e.message);
    } catch (e) {
      throw AppAuthException('Gagal mendaftar: $e');
    }
  }

  Future<void> signOut() async {
    try {
      await auth.signOut();
    } catch (e) {
      debugPrint('[SupabaseService] Gagal sign out: $e');
    }
  }

  // ===========================================================================
  // 4. REALTIME STREAM ANTREAN (SUPABASE WEBSOCKET REALTIME ENGINE)
  // ===========================================================================
  /// Stream seluruh antrean aktif untuk tenant tertentu di hari ini
  Stream<List<Map<String, dynamic>>> streamTodayTenantQueues(String tenantId) {
    return client
        .from('queues')
        .stream(primaryKey: ['id'])
        .eq('tenant_id', tenantId)
        .order('queue_number', ascending: true);
  }

  /// Stream perubahan satu tiket antrean tertentu (misal: saat status berubah menjadi 'calling' atau 'serving')
  Stream<Map<String, dynamic>?> streamSingleQueueTicket(String queueId) {
    return client
        .from('queues')
        .stream(primaryKey: ['id'])
        .eq('id', queueId)
        .map((records) => records.isNotEmpty ? records.first : null);
  }

  // ===========================================================================
  // 5. UJI KONEKTIVITAS KE DATABASE SUPABASE
  // ===========================================================================
  /// Memeriksa apakah URL dan Key Supabase valid serta database dapat diakses
  Future<bool> testConnection() async {
    try {
      final response = await client
          .from('subscription_plans')
          .select('id, name')
          .limit(1);
      return response.isNotEmpty;
    } catch (e) {
      debugPrint('[SupabaseService] Test koneksi gagal: $e');
      return false;
    }
  }
}
