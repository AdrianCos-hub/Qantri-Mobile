import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/subscription_plan_entity.dart';

class QrisPaymentDialog extends StatefulWidget {
  final SubscriptionPlanEntity plan;
  final Future<void> Function(XFile? file, String? note) onUploadProof;

  const QrisPaymentDialog({
    super.key,
    required this.plan,
    required this.onUploadProof,
  });

  @override
  State<QrisPaymentDialog> createState() => _QrisPaymentDialogState();
}

class _QrisPaymentDialogState extends State<QrisPaymentDialog> {
  final ImagePicker _picker = ImagePicker();
  XFile? _pickedFile;
  Uint8List? _previewBytes;
  bool _isSimulatedProof = false;
  bool _isSubmitting = false;

  Future<void> _pickImage() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        imageQuality: 85,
      );
      if (file != null) {
        final bytes = await file.readAsBytes();
        setState(() {
          _pickedFile = file;
          _previewBytes = bytes;
          _isSimulatedProof = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Tidak dapat membuka galeri ($e). Gunakan simulasi bukti bayar.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasProof = _pickedFile != null || _isSimulatedProof;

    return AlertDialog(
      title: Text('Pembayaran Paket ${widget.plan.name}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Total: Rp ${widget.plan.price.toStringAsFixed(0)} / Bulan',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'QRIS STATIS QANTRI',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                        color: Colors.red,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  QrImageView(
                    data:
                        '00020101021126570011ID.QANTRI.WWW01189360001400001234560215ID10200392819280303UMI51440014ID.CO.QRIS.WWW0215ID10200392819285303360540${widget.plan.price.toStringAsFixed(0)}5802ID5917PT QANTRI DIGITAL6007JAKARTA6304ABCD',
                    version: QrVersions.auto,
                    size: 165,
                    backgroundColor: Colors.white,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'PT Qantri Indonesia Digital',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const Text(
                    'NMID: ID1020039281928',
                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Atau transfer manual ke Rekening BCA:\n123-456-7890 a/n PT Qantri Indonesia',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.primaryDark, fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(height: 16),

            // Form Upload Bukti Transfer
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Unggah Bukti Transfer:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            if (_previewBytes != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  _previewBytes!,
                  height: 120,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 8),
            ] else if (_isSimulatedProof) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade300),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Bukti Transfer Simulasi dipilih (receipt_qris_demo.jpg)',
                        style: TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isSubmitting ? null : _pickImage,
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: Text(
                      _pickedFile == null ? 'Pilih Gambar' : 'Ganti Gambar',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _isSubmitting
                      ? null
                      : () {
                          setState(() {
                            _pickedFile = null;
                            _previewBytes = null;
                            _isSimulatedProof = true;
                          });
                        },
                  child: const Text('Demo Struk', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton.icon(
          onPressed: (!hasProof || _isSubmitting)
              ? null
              : () async {
                  setState(() => _isSubmitting = true);
                  await widget.onUploadProof(
                    _pickedFile,
                    _isSimulatedProof ? 'demo://qris-proof-${widget.plan.name.toLowerCase()}' : null,
                  );
                  if (context.mounted) {
                    Navigator.pop(context);
                  }
                },
          icon: _isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.upload_file),
          label: const Text('Kirim Bukti Bayar'),
        ),
      ],
    );
  }
}
