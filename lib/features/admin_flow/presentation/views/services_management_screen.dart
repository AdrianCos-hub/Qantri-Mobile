import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/presentation/widgets/empty_state_view.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/admin_service_entity.dart';
import '../controllers/admin_dashboard_controller.dart';

class ServicesManagementScreen extends ConsumerStatefulWidget {
  final String tenantId;

  const ServicesManagementScreen({super.key, required this.tenantId});

  @override
  ConsumerState<ServicesManagementScreen> createState() =>
      _ServicesManagementScreenState();
}

class _ServicesManagementScreenState
    extends ConsumerState<ServicesManagementScreen> {
  Future<void> _openServiceDialog({AdminServiceEntity? existing}) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final prefixCtrl = TextEditingController(text: existing?.prefixCode ?? 'A');
    final durationCtrl = TextEditingController(
      text: (existing?.durationMinutes ?? 30).toString(),
    );
    final priceCtrl = TextEditingController(
      text: (existing?.price ?? 0).toInt().toString(),
    );
    bool isActive = existing?.isActive ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: Text(
            existing == null ? 'Tambah Layanan Baru' : 'Ubah Layanan',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Layanan *',
                      hintText: 'Contoh: Potong Rambut Dewasa',
                    ),
                    validator: (val) => (val == null || val.trim().isEmpty)
                        ? 'Nama layanan wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: prefixCtrl,
                    maxLength: 3,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Kode Prefix Antrean *',
                      hintText: 'Misal: A, B, C',
                      helperText: 'Dipakai untuk nomor antrean, misal A-01',
                    ),
                    validator: (val) {
                      final cleaned = (val ?? '')
                          .trim()
                          .replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
                      if (cleaned.isEmpty) {
                        return 'Prefix wajib diisi (contoh: A)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Harga (Rp) *',
                      prefixText: 'Rp ',
                    ),
                    validator: (val) {
                      final parsed = double.tryParse(val?.trim() ?? '');
                      if (parsed == null || parsed < 0) {
                        return 'Masukkan nominal harga valid';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: durationCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Estimasi Durasi (Menit) *',
                    ),
                    validator: (val) {
                      final parsed = int.tryParse(val?.trim() ?? '');
                      if (parsed == null || parsed <= 0) {
                        return 'Durasi minimal 1 menit';
                      }
                      return null;
                    },
                  ),
                  if (existing != null) ...[
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Layanan Aktif'),
                      value: isActive,
                      activeThumbColor: AppColors.primaryMaroon,
                      onChanged: (v) => setModal(() => isActive = v),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            SizedBox(
              width: 130,
              child: ElevatedButton(
                onPressed: () {
                  if (formKey.currentState?.validate() == true) {
                    Navigator.pop(ctx, true);
                  }
                },
                child: const Text('Simpan'),
              ),
            ),
          ],
        ),
      ),
    );

    if (saved != true || !mounted) return;
    final ds = ref.read(adminMerchantDataSourceProvider);
    try {
      if (existing == null) {
        await ds.createService(
          tenantId: widget.tenantId,
          name: nameCtrl.text,
          prefixCode: prefixCtrl.text,
          durationMinutes: int.tryParse(durationCtrl.text.trim()) ?? 30,
          price: double.tryParse(priceCtrl.text.trim()) ?? 0,
        );
      } else {
        await ds.updateService(
          serviceId: existing.id,
          name: nameCtrl.text,
          prefixCode: prefixCtrl.text,
          durationMinutes: int.tryParse(durationCtrl.text.trim()) ?? 30,
          price: double.tryParse(priceCtrl.text.trim()) ?? 0,
          isActive: isActive,
        );
      }
      if (!mounted) return;
      ref.invalidate(adminServicesProvider(widget.tenantId));
      NotificationService.instance.showSuccess(
        context,
        'Data layanan berhasil disimpan.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    }
  }

  Future<void> _toggleActive(AdminServiceEntity service, bool value) async {
    try {
      await ref.read(adminMerchantDataSourceProvider).toggleServiceActive(
            serviceId: service.id,
            isActive: value,
          );
      if (!mounted) return;
      ref.invalidate(adminServicesProvider(widget.tenantId));
      NotificationService.instance.showSuccess(
        context,
        value
            ? 'Layanan "${service.name}" diaktifkan.'
            : 'Layanan "${service.name}" dinonaktifkan.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    }
  }

  Future<void> _deleteService(AdminServiceEntity service) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Layanan?'),
        content: Text(
          'Layanan "${service.name}" akan dihapus permanen dari katalog toko Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      await ref.read(adminMerchantDataSourceProvider).deleteService(service.id);
      if (!mounted) return;
      ref.invalidate(adminServicesProvider(widget.tenantId));
      NotificationService.instance.showSuccess(
        context,
        'Layanan "${service.name}" dihapus.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final servicesAsync = ref.watch(adminServicesProvider(widget.tenantId));

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  const Text(
                    'Katalog Layanan Toko',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(
                    width: 175,
                    child: ElevatedButton.icon(
                      onPressed: () => _openServiceDialog(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tambah Layanan'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: servicesAsync.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primaryMaroon,
                    ),
                  ),
                  error: (err, _) => ErrorStateView(
                    message: err.toString(),
                    onRetry: () =>
                        ref.invalidate(adminServicesProvider(widget.tenantId)),
                  ),
                  data: (services) {
                    if (services.isEmpty) {
                      return const EmptyStateView(
                        icon: Icons.design_services_outlined,
                        title: 'Belum Ada Layanan',
                        subtitle:
                            'Tambahkan layanan pertama agar pelanggan dapat memilih layanan saat mengambil antrean.',
                      );
                    }
                    return RefreshIndicator(
                      color: AppColors.primaryMaroon,
                      onRefresh: () async =>
                          ref.invalidate(adminServicesProvider(widget.tenantId)),
                      child: ListView.separated(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: services.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (ctx, idx) {
                          final item = services[idx];
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: item.isActive
                                          ? AppColors.softMaroon
                                          : AppColors.background,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      item.prefixCode,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                        color: item.isActive
                                            ? AppColors.primaryMaroon
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${item.durationMinutes} menit • ${DateFormatter.formatRupiah(item.price)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: item.isActive,
                                    activeThumbColor: AppColors.primaryMaroon,
                                    onChanged: (val) =>
                                        _toggleActive(item, val),
                                  ),
                                  IconButton(
                                    tooltip: 'Ubah Layanan',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () =>
                                        _openServiceDialog(existing: item),
                                  ),
                                  IconButton(
                                    tooltip: 'Hapus Layanan',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: AppColors.error,
                                    ),
                                    onPressed: () => _deleteService(item),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
