import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qantri/core/services/supabase_service.dart';
import 'package:qantri/features/auth/domain/entities/user_entity.dart';
import 'package:qantri/features/auth/presentation/controllers/auth_controller.dart';

final customerAuthProvider = StateNotifierProvider<CustomerAuthController, AsyncValue<UserEntity?>>((ref) {
  final authRepo = ref.watch(authRepositoryProvider);
  return CustomerAuthController(authRepo);
});

class CustomerAuthController extends StateNotifier<AsyncValue<UserEntity?>> {
  final dynamic _authRepository;

  CustomerAuthController(this._authRepository) : super(const AsyncValue.loading()) {
    checkCurrentUser();
  }

  Future<void> checkCurrentUser() async {
    try {
      final user = await _authRepository.getCurrentUser();
      state = AsyncValue.data(user);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<UserEntity?> signInWithEmail(String email, String password) async {
    state = const AsyncValue.loading();
    try {
      final user = await _authRepository.signInWithEmailPassword(email, password);
      state = AsyncValue.data(user);
      return user;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<UserEntity?> signUpWithEmail({
    required String email,
    required String password,
    String? fullName,
    String? phone,
  }) async {
    state = const AsyncValue.loading();
    try {
      await SupabaseService.instance.signUpWithEmail(
        email: email,
        password: password,
        fullName: fullName,
        phone: phone,
      );
      final user = await _authRepository.getCurrentUser();
      state = AsyncValue.data(user);
      return user;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<UserEntity?> signInWithGoogle() async {
    state = const AsyncValue.loading();
    try {
      final user = await _authRepository.signInWithGoogle();
      state = AsyncValue.data(user);
      return user;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _authRepository.signOut();
    state = const AsyncValue.data(null);
  }

  /// Cek apakah pengguna saat ini memiliki antrean aktif (waiting, calling, serving) di tenant tertentu
  Future<bool> hasActiveQueueInTenant(String tenantId) async {
    final client = SupabaseService.instance.client;
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null) return false;

    final today = DateTime.now().toIso8601String().substring(0, 10);
    try {
      final response = await client
          .from('queues')
          .select('id')
          .eq('tenant_id', tenantId)
          .eq('customer_id', currentUserId)
          .eq('queue_date', today)
          .filter('status', 'in', ['waiting', 'calling', 'serving'])
          .limit(1);

      return (response as List).isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}
