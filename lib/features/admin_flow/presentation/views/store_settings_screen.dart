import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/admin_store_settings_entity.dart';
import '../controllers/admin_dashboard_controller.dart';

class StoreSettingsScreen extends ConsumerStatefulWidget {
  final String tenantId;

  const StoreSettingsScreen({super.key, required this.tenantId});

  @override
  ConsumerState<StoreSettingsScreen> createState() =>
      _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends ConsumerState<StoreSettingsScreen> {
  final _profileFormKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _typeCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  bool _isStoreOpen = true;
  bool _savingProfile = false;
  String? _seededStoreId;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _typeCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  void _syncControllers(AdminStoreSettingsEntity store) {
    if (_seededStoreId == store.id) return;
    _seededStoreId = store.id;
    _nameCtrl.text = store.name;
    _typeCtrl.text = store.businessType;
    _phoneCtrl.text = store.phone ?? '';
    _addressCtrl.text = store.address ?? '';
    _isStoreOpen = store.isActive;
  }

  Future<void> _saveProfile() async {
    if (_profileFormKey.currentState?.validate() != true) return;
    setState(() => _savingProfile = true);
    try {
      await ref.read(adminMerchantDataSourceProvider).updateTenantInfo(
            tenantId: widget.tenantId,
            name: _nameCtrl.text,
            businessType: _typeCtrl.text,
            phone: _phoneCtrl.text,
            address: _addressCtrl.text,
            isActive: _isStoreOpen,
          );
      if (!mounted) return;
      _seededStoreId = null;
      ref.invalidate(adminStoreSettingsProvider(widget.tenantId));
      NotificationService.instance.showSuccess(
        context,
        'Profil & status buka toko berhasil disimpan.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _toggleStoreManual(bool open) async {
    setState(() => _isStoreOpen = open);
    try {
      await ref.read(adminMerchantDataSourceProvider).toggleStoreOpen(
            tenantId: widget.tenantId,
            isActive: open,
          );
      if (!mounted) return;
      ref.invalidate(adminStoreSettingsProvider(widget.tenantId));
      NotificationService.instance.showSuccess(
        context,
        open
            ? 'Toko dibuka kembali untuk antrean pelanggan.'
            : 'Toko ditutup sementara secara manual.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isStoreOpen = !open);
      NotificationService.instance.showError(context, e.toString());
    }
  }

  Future<void> _shareStoreLink(AdminStoreSettingsEntity store) async {
    final link = 'https://${AppConstants.deepLinkDomain}/toko/${store.slug}';
    final text = Uri.encodeComponent(
      'Ambil antrean online di ${store.name} lewat Qantri: $link',
    );
    final waUri = Uri.parse('https://wa.me/?text=$text');
    try {
      final launched = await launchUrl(
        waUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        await Clipboard.setData(ClipboardData(text: link));
        if (mounted) {
          NotificationService.instance.showSuccess(
            context,
            'Tautan antrean disalin ke clipboard.',
          );
        }
      }
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: link));
      if (mounted) {
        NotificationService.instance.showSuccess(
          context,
          'Tautan antrean disalin ke clipboard.',
        );
      }
    }
  }

  void _showQrPosterModal(AdminStoreSettingsEntity store) {
    final link = 'https://${AppConstants.deepLinkDomain}/toko/${store.slug}';
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Poster Header Merah Maroon & Emas siap cetak meja kasir
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.primaryMaroon,
                      AppColors.primaryMaroonDark,
                    ],
                  ),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Image.asset(
                            AppConstants.logoAssetPath,
                            height: 24,
                            width: 24,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.storefront,
                              size: 20,
                              color: AppColors.primaryMaroon,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'QANTRI DIGITAL QUEUE',
                          style: TextStyle(
                            color: AppColors.secondaryGold,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      store.name.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'PINDAI QR UNTUK AMBIL ANTREAN',
                      style: TextStyle(
                        color: AppColors.softGold,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.secondaryGold,
                          width: 2,
                        ),
                      ),
                      child: QrImageView(
                        data: link,
                        size: 210,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      link,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryMaroon,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Cetak atau pajang poster QR ini di meja kasir / pintu toko.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: link));
                            NotificationService.instance.showSuccess(
                              context,
                              'Tautan toko disalin ke clipboard.',
                            );
                          },
                          icon: const Icon(Icons.copy, size: 17),
                          label: const Text('Salin Link'),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryMaroon,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _shareStoreLink(store),
                          icon: const Icon(Icons.share, size: 17),
                          label: const Text('Bagikan Link'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Tutup'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickTimeForController(TextEditingController ctrl) async {
    final parts = ctrl.text.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.isNotEmpty ? parts[0] : '08') ?? 8,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '00') ?? 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      ctrl.text = '$hh:$mm';
    }
  }

  Future<void> _editOperatingHour(
    int dayOfWeek,
    AdminOperatingHourEntity? current,
  ) async {
    final formKey = GlobalKey<FormState>();
    final openCtrl = TextEditingController(text: current?.openTime ?? '08:00');
    final closeCtrl =
        TextEditingController(text: current?.closeTime ?? '21:00');
    final cutoffCtrl =
        TextEditingController(text: current?.cutoffTime ?? '20:30');
    bool isClosed = current?.isClosed ?? false;
    final hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: Text(
            'Jam Operasional — ${DateFormatter.getDayNameId(dayOfWeek)}',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tutup / Libur'),
                  value: isClosed,
                  activeThumbColor: AppColors.primaryMaroon,
                  onChanged: (v) => setModal(() => isClosed = v),
                ),
                TextFormField(
                  controller: openCtrl,
                  decoration: InputDecoration(
                    labelText: 'Jam Buka (HH:MM)',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.access_time),
                      onPressed: () => _pickTimeForController(openCtrl),
                    ),
                  ),
                  validator: (v) =>
                      !hhmm.hasMatch(v?.trim() ?? '') ? 'Format HH:MM' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: closeCtrl,
                  decoration: InputDecoration(
                    labelText: 'Jam Tutup (HH:MM)',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.access_time),
                      onPressed: () => _pickTimeForController(closeCtrl),
                    ),
                  ),
                  validator: (v) =>
                      !hhmm.hasMatch(v?.trim() ?? '') ? 'Format HH:MM' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: cutoffCtrl,
                  decoration: InputDecoration(
                    labelText: 'Batas Ambil Antrean / Cutoff (HH:MM)',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.access_time),
                      onPressed: () => _pickTimeForController(cutoffCtrl),
                    ),
                  ),
                  validator: (v) =>
                      !hhmm.hasMatch(v?.trim() ?? '') ? 'Format HH:MM' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            SizedBox(
              width: 120,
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
    try {
      await ref.read(adminMerchantDataSourceProvider).upsertOperatingHour(
            tenantId: widget.tenantId,
            dayOfWeek: dayOfWeek,
            openTime: openCtrl.text.trim(),
            closeTime: closeCtrl.text.trim(),
            cutoffTime: cutoffCtrl.text.trim(),
            isClosed: isClosed,
          );
      if (!mounted) return;
      ref.invalidate(adminStoreSettingsProvider(widget.tenantId));
      NotificationService.instance.showSuccess(
        context,
        'Jam operasional diperbarui.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync =
        ref.watch(adminStoreSettingsProvider(widget.tenantId));

    return settingsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.primaryMaroon),
      ),
      error: (err, _) => ErrorStateView(
        message: err.toString(),
        onRetry: () =>
            ref.invalidate(adminStoreSettingsProvider(widget.tenantId)),
      ),
      data: (store) {
        _syncControllers(store);
        final byDay = {for (final h in store.operatingHours) h.dayOfWeek: h};
        final storeUrl =
            'https://${AppConstants.deepLinkDomain}/toko/${store.slug}';

        return RefreshIndicator(
          color: AppColors.primaryMaroon,
          onRefresh: () async {
            _seededStoreId = null;
            ref.invalidate(adminStoreSettingsProvider(widget.tenantId));
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Poster QR Code Toko
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: AppColors.secondaryGold.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final compact = box.maxWidth < 500;
                            final qrThumb = Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.secondaryGold,
                                ),
                              ),
                              child: QrImageView(
                                data: storeUrl,
                                size: 96,
                                backgroundColor: Colors.white,
                              ),
                            );
                            final info = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Poster QR Code Toko',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  storeUrl,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryMaroon,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            AppColors.primaryMaroon,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () =>
                                          _showQrPosterModal(store),
                                      icon: const Icon(
                                        Icons.qr_code_2,
                                        size: 18,
                                      ),
                                      label: const Text('Lihat Poster QR'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(text: storeUrl),
                                        );
                                        NotificationService.instance
                                            .showSuccess(
                                          context,
                                          'Tautan toko disalin ke clipboard.',
                                        );
                                      },
                                      icon: const Icon(Icons.copy, size: 17),
                                      label: const Text('Salin Link'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => _shareStoreLink(store),
                                      icon: const Icon(Icons.share, size: 17),
                                      label: const Text('Bagikan'),
                                    ),
                                  ],
                                ),
                              ],
                            );

                            if (compact) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Center(child: qrThumb),
                                  const SizedBox(height: 12),
                                  info,
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                qrThumb,
                                const SizedBox(width: 16),
                                Expanded(child: info),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 2. Pengaturan Profil Toko & Toggle Buka/Tutup Manual
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Form(
                          key: _profileFormKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Profil Toko & Status Operasional Manual',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 10),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  _isStoreOpen
                                      ? 'Toko Sedang BUKA'
                                      : 'Toko Sedang TUTUP (Manual)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: _isStoreOpen
                                        ? AppColors.success
                                        : AppColors.error,
                                  ),
                                ),
                                subtitle: const Text(
                                  'Pelanggan hanya dapat mengambil antrean saat toko dibuka.',
                                  style: TextStyle(fontSize: 12),
                                ),
                                value: _isStoreOpen,
                                activeThumbColor: AppColors.success,
                                onChanged: _toggleStoreManual,
                              ),
                              const Divider(height: 20),
                              TextFormField(
                                controller: _nameCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Nama Toko *',
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().length < 2)
                                        ? 'Nama toko minimal 2 karakter'
                                        : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _typeCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Kategori / Jenis Usaha',
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _phoneCtrl,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: 'Nomor Telepon / WhatsApp Toko',
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _addressCtrl,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'Alamat Lengkap Toko',
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: _savingProfile ? null : _saveProfile,
                                icon: const Icon(Icons.save_outlined),
                                label: Text(
                                  _savingProfile
                                      ? 'Menyimpan...'
                                      : 'Simpan Profil Toko',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // 3. Jadwal Jam Operasional 7 Hari
                    const Text(
                      'Jadwal Jam Operasional (7 Hari)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...List.generate(7, (idx) {
                      final day = idx + 1;
                      final h = byDay[day];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            title: Text(
                              DateFormatter.getDayNameId(day),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              h == null
                                  ? 'Belum diatur'
                                  : h.isClosed
                                      ? 'Tutup / Libur'
                                      : 'Buka ${h.openTime} - Tutup ${h.closeTime} (Cutoff: ${h.cutoffTime})',
                            ),
                            trailing: IconButton(
                              tooltip: 'Ubah Jam',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _editOperatingHour(day, h),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
