import 'package:supabase_flutter/supabase_flutter.dart';
import '../entities/user_entity.dart';

class SignUpOutcome {
  final UserEntity? user;
  final bool requiresEmailConfirmation;

  const SignUpOutcome({
    this.user,
    required this.requiresEmailConfirmation,
  });
}

abstract class AuthRepository {
  Stream<AuthState> get onAuthStateChange;
  UserEntity? get cachedUser;

  Future<UserEntity?> getCurrentUserProfile();

  Future<UserEntity> signInWithEmail({
    required String email,
    required String password,
  });

  Future<SignUpOutcome> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required String role,
    String? storeName,
    String? storePhone,
    String? businessType,
  });

  Future<UserEntity?> signInWithGoogle();

  Future<void> signOut();
}
