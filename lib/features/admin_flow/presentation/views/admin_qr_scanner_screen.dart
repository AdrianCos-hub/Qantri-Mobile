import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../../core/theme/app_colors.dart';
import '../controllers/admin_dashboard_controller.dart';

class AdminQrScannerScreen extends ConsumerStatefulWidget {
  final String tenantId;

  const AdminQrScannerScreen({super.key, required this.tenantId});

  @override
  ConsumerState<AdminQrScannerScreen> createState() => _AdminQrScannerScreenState();
}

class _AdminQrScannerScreenState extends ConsumerState<AdminQrScannerScreen> {
  final MobileScannerController _scannerController = MobileScannerController();
  final TextEditingController _manualCodeController = TextEditingController();
  bool _isProcessing = false;

  @override
  void dispose() {
    _scannerController.dispose();
    _manualCodeController.dispose();
    super.dispose();
  }

  Future<void> _verifyTicket(String code) async {
    if (_isProcessing || code.trim().isEmpty) return;
    setState(() => _isProcessing = true);

    try {
      final controller = ref.read(adminDashboardControllerProvider.notifier);
      final queue = await controller.verifyQueueByQr(widget.tenantId, code.trim());

      if (!mounted) return;

      if (queue == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Tiket "$code" tidak ditemukan pada antrean hari ini.'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isProcessing = false);
        return;
      }

      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.verified, color: Colors.green),
              SizedBox(width: 8),
              Text('Tiket Antrean Valid'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Text(
                  queue.formattedQueueNumber,
                  style: const TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const Divider(),
              Text('Pelanggan: ${queue.customerName}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('No. HP: ${queue.customerPhone}'),
              Text('Layanan: ${queue.serviceName ?? "Layanan Umum"}'),
              Text('Status Saat Ini: ${queue.status.toUpperCase()}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
            if (queue.status == 'waiting' || queue.status == 'calling' || queue.status == 'skipped')
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                onPressed: () async {
                  await controller.startServing(queue.id);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Tiket ${queue.formattedQueueNumber} (${queue.customerName}) terverifikasi & mulai dilayani!',
                        ),
                        backgroundColor: Colors.green,
                      ),
                    );
                    Navigator.pop(context);
                  }
                },
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Verifikasi & Layani'),
              ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan QR Tiket Pelanggan'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on),
            tooltip: 'Senter',
            onPressed: () => _scannerController.toggleTorch(),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: Stack(
              children: [
                MobileScanner(
                  controller: _scannerController,
                  onDetect: (capture) {
                    final barcodes = capture.barcodes;
                    if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                      _verifyTicket(barcodes.first.rawValue!);
                    }
                  },
                  errorBuilder: (context, error, child) {
                    return Container(
                      color: Colors.black87,
                      padding: const EdgeInsets.all(24),
                      child: const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.videocam_off, color: Colors.white54, size: 54),
                            SizedBox(height: 12),
                            Text(
                              'Kamera tidak aktif di perangkat/browser ini.\nGunakan verifikasi kode tiket manual di bawah untuk testing.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                // Scanner Overlay Box
                Center(
                  child: Container(
                    width: 230,
                    height: 230,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.primary, width: 3),
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Manual / Demo Verification Panel
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(15),
                  blurRadius: 8,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Verifikasi Manual / Simulasi Kode Tiket',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _manualCodeController,
                        decoration: const InputDecoration(
                          hintText: 'Masukkan Nomor (mis. A-03) atau ID Tiket',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _isProcessing
                          ? null
                          : () => _verifyTicket(_manualCodeController.text),
                      child: const Text('Cek'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.qr_code, size: 16),
                      label: const Text('Simulasi Scan A-03'),
                      onPressed: () => _verifyTicket('A-03'),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.qr_code, size: 16),
                      label: const Text('Simulasi Scan A-04'),
                      onPressed: () => _verifyTicket('A-04'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
