import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/presentation/widgets/empty_state_view.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/admin_service_entity.dart';
import '../controllers/admin_dashboard_controller.dart';

class ServicesManagementScreen extends ConsumerWidget {
  final String tenantId;

  const ServicesManagementScreen({super.key, required this.tenantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final servicesAsync = ref.watch(adminServicesProvider(tenantId));

    return Scaffold(
      body: servicesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => ErrorStateView(
          message: 'Gagal memuat daftar layanan: $err',
          onRetry: () => ref.read(adminServicesProvider(tenantId).notifier).loadServices(),
        ),
        data: (services) {
          if (services.isEmpty) {
            return EmptyStateView(
              icon: Icons.design_services_outlined,
              title: 'Belum Ada Layanan Terdaftar',
              description: 'Tambahkan layanan pertama toko Anda agar pelanggan dapat memilih layanan saat mengantre.',
              actionLabel: 'Tambah Layanan',
              onAction: () => _showServiceFormDialog(context, ref),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Katalog Layanan Toko',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${services.length} layanan terdaftar (${services.where((s) => s.isActive).length} aktif)',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _showServiceFormDialog(context, ref),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Tambah'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...services.map(
                (service) => Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: service.isActive ? AppColors.border : Colors.grey.shade300,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14.0),
                    child: Row(
                      children: [
                        // Kode Prefix Antrean (A, B, C)
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: service.isActive
                                ? AppColors.primaryLight.withAlpha(70)
                                : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              service.prefix,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: service.isActive ? AppColors.primary : Colors.grey,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                service.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: service.isActive ? AppColors.textPrimary : Colors.grey,
                                  decoration: service.isActive ? null : TextDecoration.lineThrough,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 12,
                                children: [
                                  Text(
                                    'Rp ${service.price.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  Text(
                                    '• ${service.durationMinutes} Menit',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: service.isActive,
                          onChanged: (val) {
                            ref
                                .read(adminServicesProvider(tenantId).notifier)
                                .toggleServiceActive(service, val);
                          },
                        ),
                        PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'edit') {
                              _showServiceFormDialog(context, ref, existing: service);
                            } else if (value == 'delete') {
                              _confirmDelete(context, ref, service);
                            }
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 18),
                                  SizedBox(width: 8),
                                  Text('Edit Layanan'),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                  SizedBox(width: 8),
                                  Text('Hapus Layanan', style: TextStyle(color: Colors.red)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 70),
            ],
          );
        },
      ),
    );
  }

  void _showServiceFormDialog(
    BuildContext context,
    WidgetRef ref, {
    AdminServiceEntity? existing,
  }) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null ? existing.price.toStringAsFixed(0) : '',
    );
    final durationCtrl = TextEditingController(
      text: existing != null ? existing.durationMinutes.toString() : '30',
    );
    final prefixCtrl = TextEditingController(text: existing?.prefix ?? 'A');

    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(existing == null ? 'Tambah Layanan Baru' : 'Edit Layanan'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Layanan',
                    hintText: 'Contoh: Potong Rambut Dewasa',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Harga (Rp)',
                          hintText: '45000',
                        ),
                        validator: (v) =>
                            (double.tryParse(v ?? '') == null) ? 'Nominal tidak valid' : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: prefixCtrl,
                        maxLength: 2,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Prefix',
                          hintText: 'A',
                          counterText: '',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Wajib' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: durationCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Estimasi Durasi (Menit)',
                    hintText: '30',
                  ),
                  validator: (v) =>
                      (int.tryParse(v ?? '') == null) ? 'Angka durasi tidak valid' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!(formKey.currentState?.validate() ?? false)) return;

              final name = nameCtrl.text.trim();
              final price = double.parse(priceCtrl.text.trim());
              final duration = int.parse(durationCtrl.text.trim());
              final prefix = prefixCtrl.text.trim().toUpperCase();

              final notifier = ref.read(adminServicesProvider(tenantId).notifier);
              if (existing == null) {
                await notifier.addService(
                  name: name,
                  price: price,
                  durationMinutes: duration,
                  prefix: prefix,
                );
              } else {
                await notifier.updateService(
                  existing.copyWith(
                    name: name,
                    price: price,
                    durationMinutes: duration,
                    prefix: prefix,
                  ),
                );
              }
              if (dCtx.mounted) Navigator.pop(dCtx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      existing == null
                          ? 'Layanan "$name" berhasil ditambahkan.'
                          : 'Layanan "$name" berhasil diperbarui.',
                    ),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: Text(existing == null ? 'Simpan Layanan' : 'Simpan Perubahan'),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    AdminServiceEntity service,
  ) {
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Hapus Layanan'),
        content: Text('Apakah Anda yakin ingin menghapus layanan "${service.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await ref
                  .read(adminServicesProvider(tenantId).notifier)
                  .deleteService(service.id);
              if (dCtx.mounted) Navigator.pop(dCtx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Layanan "${service.name}" dihapus.')),
                );
              }
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }
}
