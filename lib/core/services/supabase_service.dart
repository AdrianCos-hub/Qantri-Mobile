import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/app_constants.dart';

class SupabaseConnectionResult {
  final bool success;
  final String message;

  const SupabaseConnectionResult({
    required this.success,
    required this.message,
  });
}

class SupabaseService {
  SupabaseService._();

  static final SupabaseService instance = SupabaseService._();
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    await Supabase.initialize(
      url: AppConstants.supabaseUrl,
      publishableKey: AppConstants.supabaseAnonKey,
    );
    _initialized = true;
  }

  SupabaseClient get client => Supabase.instance.client;
  GoTrueClient get auth => Supabase.instance.client.auth;

  Future<SupabaseConnectionResult> testConnection() async {
    try {
      final response = await client
          .from('subscription_plans')
          .select('id, name')
          .limit(1);

      if (response.isNotEmpty) {
        return const SupabaseConnectionResult(
          success: true,
          message:
              'Koneksi ke database Supabase BERHASIL! Skema tabel aktif.',
        );
      }

      return const SupabaseConnectionResult(
        success: false,
        message:
            'Terhubung ke Supabase, namun tabel subscription_plans masih kosong. Jalankan supabase_schema.sql terlebih dahulu.',
      );
    } on PostgrestException catch (e) {
      return SupabaseConnectionResult(
        success: false,
        message:
            'Koneksi gagal: ${e.message}. Pastikan skrip supabase_schema.sql sudah dijalankan.',
      );
    } catch (e) {
      return SupabaseConnectionResult(
        success: false,
        message: 'Koneksi gagal: $e',
      );
    }
  }
}
