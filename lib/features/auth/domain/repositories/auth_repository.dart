import '../entities/user_entity.dart';

abstract class AuthRepository {
  Future<UserEntity?> getCurrentUser();
  Future<UserEntity?> signInWithGoogle();
  Future<UserEntity> signInWithEmailPassword(String email, String password);
  Future<UserEntity?> signUpCustomer({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  });
  Future<UserEntity?> signUpPartnerMerchant({
    required String email,
    required String password,
    required String fullName,
    required String storeName,
    required String businessType,
    String? phone,
  });
  Future<String?> getActiveCustomerTicketId();
  Future<void> signOut();
  Stream<UserEntity?> authStateChanges();
}
