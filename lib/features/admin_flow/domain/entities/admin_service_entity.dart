class AdminServiceEntity {
  final String id;
  final String tenantId;
  final String name;
  final double price;
  final int durationMinutes;
  final String prefix; // e.g. 'A', 'B', 'C'
  final bool isActive;

  const AdminServiceEntity({
    required this.id,
    required this.tenantId,
    required this.name,
    required this.price,
    required this.durationMinutes,
    this.prefix = 'A',
    this.isActive = true,
  });

  AdminServiceEntity copyWith({
    String? id,
    String? tenantId,
    String? name,
    double? price,
    int? durationMinutes,
    String? prefix,
    bool? isActive,
  }) {
    return AdminServiceEntity(
      id: id ?? this.id,
      tenantId: tenantId ?? this.tenantId,
      name: name ?? this.name,
      price: price ?? this.price,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      prefix: prefix ?? this.prefix,
      isActive: isActive ?? this.isActive,
    );
  }

  factory AdminServiceEntity.fromJson(Map<String, dynamic> json) {
    return AdminServiceEntity(
      id: (json['id'] ?? '').toString(),
      tenantId: (json['tenant_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      price: (json['price'] as num?)?.toDouble() ?? 0,
      durationMinutes: json['duration_minutes'] as int? ?? 30,
      prefix: (json['prefix'] ?? 'A').toString(),
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}
