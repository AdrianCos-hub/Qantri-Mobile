import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/subscription_plan_entity.dart';
import '../controllers/subscription_controller.dart';

class QrisPaymentDialog extends ConsumerStatefulWidget {
  final String tenantId;
  final SubscriptionPlanEntity plan;

  const QrisPaymentDialog({
    super.key,
    required this.tenantId,
    required this.plan,
  });

  @override
  ConsumerState<QrisPaymentDialog> createState() => _QrisPaymentDialogState();
}

class _QrisPaymentDialogState extends ConsumerState<QrisPaymentDialog> {
  Uint8List? _selectedBytes;
  String? _selectedName;
  bool _submitting = false;

  Future<void> _pickProofImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1400,
      imageQuality: 85,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      if (!mounted) return;
      NotificationService.instance.showWarning(
        context,
        'Ukuran gambar maksimal 5 MB.',
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _selectedBytes = bytes;
      _selectedName = picked.name;
    });
  }

  Future<void> _submitProof() async {
    if (_selectedBytes == null) {
      NotificationService.instance.showWarning(
        context,
        'Silakan pilih foto bukti transfer/QRIS terlebih dahulu.',
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref.read(subscriptionRepositoryProvider).submitPaymentProof(
            tenantId: widget.tenantId,
            planId: widget.plan.id,
            imageBytes: _selectedBytes!,
            fileName: _selectedName ?? 'qris_proof.jpg',
          );
      if (!mounted) return;
      ref.invalidate(tenantSubscriptionProvider(widget.tenantId));
      ref.invalidate(tenantSubscriptionHistoryProvider(widget.tenantId));
      Navigator.pop(context, true);
      NotificationService.instance.showSuccess(
        context,
        'Bukti pembayaran terkirim. Menunggu verifikasi Super Admin.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(platformSettingsProvider);
    final settings = settingsAsync.valueOrNull;
    final merchantName = settings?.qrisMerchantName ?? AppConstants.qrisMerchantName;
    final nmid = settings?.qrisNmid ?? AppConstants.qrisNmid;
    final bankInfo = settings?.bankAccountInfo ?? AppConstants.bankAccountInfo;
    final uploadedQrisUrl = settings?.qrisImageUrl;

    final qrisPayload =
        '00020101021126590014ID.CO.QRIS.WWW0118${nmid}520459995303360540${widget.plan.price.toInt()}5802ID5915${merchantName}6007JAKARTA';

    return AlertDialog(
      title: Text(
        'Upgrade ke Paket ${widget.plan.name}',
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.softGold.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.secondaryGold.withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'QRIS Statis $merchantName',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'NMID: $nmid',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (uploadedQrisUrl != null && uploadedQrisUrl.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          color: Colors.white,
                          padding: const EdgeInsets.all(6),
                          child: Image.network(
                            uploadedQrisUrl,
                            height: 196,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => QrImageView(
                              data: qrisPayload,
                              size: 168,
                              backgroundColor: Colors.white,
                            ),
                          ),
                        ),
                      )
                    else
                      QrImageView(
                        data: qrisPayload,
                        size: 168,
                        backgroundColor: Colors.white,
                      ),
                    const SizedBox(height: 10),
                    Text(
                      'Total Bayar: ${DateFormatter.formatRupiah(widget.plan.price)} / bulan',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryMaroon,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Atau Transfer: $bankInfo',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _submitting ? null : _pickProofImage,
                icon: const Icon(Icons.upload_file),
                label: Text(
                  _selectedName != null
                      ? 'Terpilih: $_selectedName'
                      : 'Unggah Bukti Pembayaran',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_selectedBytes != null) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    _selectedBytes!,
                    height: 140,
                    fit: BoxFit.cover,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        SizedBox(
          width: 160,
          child: ElevatedButton(
            onPressed: _submitting ? null : _submitProof,
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Kirim Bukti Bayar'),
          ),
        ),
      ],
    );
  }
}
