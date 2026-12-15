import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _remoteDataSource;
  UserEntity? _cachedUser;

  AuthRepositoryImpl({AuthRemoteDataSource? remoteDataSource})
      : _remoteDataSource = remoteDataSource ?? AuthRemoteDataSource();

  @override
  Stream<AuthState> get onAuthStateChange => _remoteDataSource.onAuthStateChange;

  @override
  UserEntity? get cachedUser => _cachedUser;

  @override
  Future<UserEntity?> getCurrentUserProfile() async {
    final profile = await _remoteDataSource.getCurrentUserProfile();
    _cachedUser = profile;
    return profile;
  }

  @override
  Future<UserEntity> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final user = await _remoteDataSource.signInWithEmail(
      email: email,
      password: password,
    );
    _cachedUser = user;
    return user;
  }

  @override
  Future<SignUpOutcome> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required String role,
    String? storeName,
    String? storePhone,
    String? businessType,
  }) async {
    final outcome = await _remoteDataSource.signUpWithEmail(
      email: email,
      password: password,
      fullName: fullName,
      role: role,
      storeName: storeName,
      storePhone: storePhone,
      businessType: businessType,
    );
    if (outcome.user != null) {
      _cachedUser = outcome.user;
    }
    return outcome;
  }

  @override
  Future<UserEntity?> signInWithGoogle() async {
    final user = await _remoteDataSource.signInWithGoogle();
    if (user != null) {
      _cachedUser = user;
    }
    return user;
  }

  @override
  Future<void> signOut() async {
    await _remoteDataSource.signOut();
    _cachedUser = null;
  }
}
