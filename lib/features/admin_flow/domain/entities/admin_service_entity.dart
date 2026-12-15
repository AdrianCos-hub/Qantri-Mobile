class AdminServiceEntity {
  final String id;
  final String tenantId;
  final String name;
  final String prefixCode;
  final int durationMinutes;
  final double price;
  final bool isActive;

  const AdminServiceEntity({
    required this.id,
    required this.tenantId,
    required this.name,
    this.prefixCode = 'A',
    required this.durationMinutes,
    required this.price,
    required this.isActive,
  });

  factory AdminServiceEntity.fromJson(Map<String, dynamic> json) {
    final rawPrefix = json['prefix_code']?.toString().trim().toUpperCase();
    return AdminServiceEntity(
      id: json['id']?.toString() ?? '',
      tenantId: json['tenant_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      prefixCode:
          (rawPrefix != null && rawPrefix.isNotEmpty) ? rawPrefix : 'A',
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 30,
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}
