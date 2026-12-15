enum UserRole {
  customer,
  admin,
  superadmin;

  static UserRole fromString(String? raw) {
    switch (raw?.toLowerCase().trim()) {
      case 'superadmin':
        return UserRole.superadmin;
      case 'admin':
        return UserRole.admin;
      default:
        return UserRole.customer;
    }
  }

  String get value => name;
}

class UserEntity {
  final String id;
  final String? email;
  final String? fullName;
  final String? phone;
  final String? avatarUrl;
  final UserRole role;
  final String? tenantId;

  const UserEntity({
    required this.id,
    this.email,
    this.fullName,
    this.phone,
    this.avatarUrl,
    this.role = UserRole.customer,
    this.tenantId,
  });

  String get displayName {
    if (fullName != null && fullName!.trim().isNotEmpty) {
      return fullName!.trim();
    }
    if (email != null && email!.isNotEmpty) {
      return email!.split('@').first;
    }
    return 'Pengguna Qantri';
  }

  bool get isSuperAdmin => role == UserRole.superadmin;
  bool get isAdmin => role == UserRole.admin;
  bool get isCustomer => role == UserRole.customer;

  UserEntity copyWith({
    String? id,
    String? email,
    String? fullName,
    String? phone,
    String? avatarUrl,
    UserRole? role,
    String? tenantId,
  }) {
    return UserEntity(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      role: role ?? this.role,
      tenantId: tenantId ?? this.tenantId,
    );
  }
}
