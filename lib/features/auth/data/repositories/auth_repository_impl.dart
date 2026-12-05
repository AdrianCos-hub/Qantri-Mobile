import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;

  AuthRepositoryImpl(this.remoteDataSource);

  @override
  Future<UserEntity?> getCurrentUser() async {
    return await remoteDataSource.getCurrentUser();
  }

  @override
  Future<UserEntity?> signInWithGoogle() async {
    return await remoteDataSource.signInWithGoogle();
  }

  @override
  Future<UserEntity> signInWithEmailPassword(String email, String password) async {
    return await remoteDataSource.signInWithEmailPassword(email, password);
  }

  @override
  Future<UserEntity?> signUpCustomer({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    return await remoteDataSource.signUpCustomer(
      email: email,
      password: password,
      fullName: fullName,
      phone: phone,
    );
  }

  @override
  Future<UserEntity?> signUpPartnerMerchant({
    required String email,
    required String password,
    required String fullName,
    required String storeName,
    required String businessType,
    String? phone,
  }) async {
    return await remoteDataSource.signUpPartnerMerchant(
      email: email,
      password: password,
      fullName: fullName,
      storeName: storeName,
      businessType: businessType,
      phone: phone,
    );
  }

  @override
  Future<String?> getActiveCustomerTicketId() async {
    return await remoteDataSource.getActiveCustomerTicketId();
  }

  @override
  Future<void> signOut() async {
    await remoteDataSource.signOut();
  }

  @override
  Stream<UserEntity?> authStateChanges() {
    return remoteDataSource.authStateChanges();
  }
}
