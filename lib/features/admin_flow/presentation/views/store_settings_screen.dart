import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/admin_store_settings_entity.dart';
import '../controllers/admin_dashboard_controller.dart';

class StoreSettingsScreen extends ConsumerStatefulWidget {
  final String tenantId;

  const StoreSettingsScreen({super.key, required this.tenantId});

  @override
  ConsumerState<StoreSettingsScreen> createState() => _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends ConsumerState<StoreSettingsScreen> {
  AdminStoreSettingsEntity? _draftSettings;
  bool _isSaving = false;

  Future<void> _pickTime(
    BuildContext context,
    AdminOperatingHour hour,
    String field, // 'open' | 'close' | 'cutoff'
  ) async {
    final currentStr = field == 'open'
        ? hour.openTime
        : field == 'close'
            ? hour.closeTime
            : hour.cutoffTime;
    final parts = currentStr.split(':').map((e) => int.tryParse(e) ?? 0).toList();
    final initial = TimeOfDay(
      hour: parts.isNotEmpty ? parts[0] : 8,
      minute: parts.length > 1 ? parts[1] : 0,
    );

    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || _draftSettings == null) return;

    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';

    final updatedHours = _draftSettings!.operatingHours.map((h) {
      if (h.dayOfWeek != hour.dayOfWeek) return h;
      if (field == 'open') return h.copyWith(openTime: formatted);
      if (field == 'close') return h.copyWith(closeTime: formatted);
      return h.copyWith(cutoffTime: formatted);
    }).toList();

    setState(() {
      _draftSettings = _draftSettings!.copyWith(operatingHours: updatedHours);
    });
  }

  Future<void> _saveChanges() async {
    if (_draftSettings == null) return;
    setState(() => _isSaving = true);
    try {
      await ref
          .read(adminStoreSettingsProvider(widget.tenantId).notifier)
          .saveSettings(_draftSettings!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pengaturan jam operasional & toko berhasil disimpan!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showPrintableQrPoster(BuildContext context, AdminStoreSettingsEntity settings) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'POSTER QR MEJA KASIR',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                settings.name,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pindai QR di bawah ini untuk mengambil nomor antrean tanpa ribet!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.primary, width: 2),
                ),
                child: QrImageView(
                  data: settings.deepLinkUrl,
                  version: QrVersions.auto,
                  size: 190,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                settings.shortDeepLink,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: settings.deepLinkUrl));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Tautan QR toko disalin ke clipboard!')),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Salin Link'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Poster QR "${settings.name}" siap diunduh / dicetak (PNG 300 DPI).',
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                      },
                      icon: const Icon(Icons.download, size: 16),
                      label: const Text('Simpan QR'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(adminStoreSettingsProvider(widget.tenantId));

    return settingsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => ErrorStateView(
        message: 'Gagal memuat pengaturan toko: $err',
        onRetry: () => ref.read(adminStoreSettingsProvider(widget.tenantId).notifier).loadSettings(),
      ),
      data: (loaded) {
        _draftSettings ??= loaded;
        final settings = _draftSettings!;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // =================================================================
            // 1. KARTU QR CODE TOKO & DEEP LINK SLUG
            // =================================================================
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(18.0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.qr_code_2, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                settings.name,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                settings.businessType,
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: QrImageView(
                        data: settings.deepLinkUrl,
                        version: QrVersions.auto,
                        size: 160,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.link, size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              settings.shortDeepLink,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryDark,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: settings.deepLinkUrl));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Tautan toko berhasil disalin!')),
                              );
                            },
                            child: const Text('Salin'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _showPrintableQrPoster(context, settings),
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Download / Bagikan QR Meja Kasir'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // =================================================================
            // 2. PENGATURAN JAM OPERASIONAL & CUTOFF TIME
            // =================================================================
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Jam Operasional & Cutoff Antrean',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Atur jam buka, tutup, dan batas terakhir ambil antrean live',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveChanges,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save_outlined, size: 18),
                  label: const Text('Simpan'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            ...settings.operatingHours.map((hour) {
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            hour.dayName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          Row(
                            children: [
                              Text(
                                hour.isClosed ? 'Libur / Tutup' : 'Buka',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: hour.isClosed ? Colors.red : Colors.green,
                                ),
                              ),
                              Switch(
                                value: !hour.isClosed,
                                onChanged: (isOpen) {
                                  final updated = settings.operatingHours.map((h) {
                                    if (h.dayOfWeek != hour.dayOfWeek) return h;
                                    return h.copyWith(isClosed: !isOpen);
                                  }).toList();
                                  setState(() {
                                    _draftSettings = settings.copyWith(operatingHours: updated);
                                  });
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (!hour.isClosed) ...[
                        const Divider(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _TimeBox(
                                label: 'Jam Buka',
                                time: hour.openTime,
                                onTap: () => _pickTime(context, hour, 'open'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _TimeBox(
                                label: 'Jam Tutup',
                                time: hour.closeTime,
                                onTap: () => _pickTime(context, hour, 'close'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _TimeBox(
                                label: 'Cutoff Live',
                                time: hour.cutoffTime,
                                highlight: true,
                                onTap: () => _pickTime(context, hour, 'cutoff'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 40),
          ],
        );
      },
    );
  }
}

class _TimeBox extends StatelessWidget {
  final String label;
  final String time;
  final bool highlight;
  final VoidCallback onTap;

  const _TimeBox({
    required this.label,
    required this.time,
    this.highlight = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: highlight ? Colors.orange.shade50 : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: highlight ? Colors.orange.shade300 : AppColors.border,
          ),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: highlight ? Colors.orange.shade800 : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              time,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: highlight ? Colors.orange.shade900 : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
