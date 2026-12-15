import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../customer_flow/presentation/widgets/queue_status_badge.dart';
import '../../domain/entities/admin_queue_entity.dart';
import '../controllers/admin_dashboard_controller.dart';

class AdminQrScannerScreen extends ConsumerStatefulWidget {
  final String tenantId;

  const AdminQrScannerScreen({super.key, required this.tenantId});

  @override
  ConsumerState<AdminQrScannerScreen> createState() =>
      _AdminQrScannerScreenState();
}

class _AdminQrScannerScreenState extends ConsumerState<AdminQrScannerScreen> {
  final TextEditingController _codeCtrl = TextEditingController();
  late final MobileScannerController _scannerCtrl;
  AdminQueueEntity? _verifiedTicket;
  bool _loading = false;
  bool _torchOn = false;

  @override
  void initState() {
    super.initState();
    _scannerCtrl = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      formats: const [BarcodeFormat.qrCode],
    );
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _scannerCtrl.dispose();
    super.dispose();
  }

  Future<void> _lookupCode(String rawCode) async {
    final code = rawCode.trim();
    if (code.isEmpty || _loading) return;
    setState(() => _loading = true);
    try {
      final ticket = await ref
          .read(adminQueueRepositoryProvider)
          .verifyTicketByCode(tenantId: widget.tenantId, code: code);
      if (!mounted) return;
      setState(() => _verifiedTicket = ticket);
      if (ticket == null) {
        NotificationService.instance.showWarning(
          context,
          'Tiket "$code" tidak ditemukan pada antrean hari ini.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyAndServe() async {
    final ticket = _verifiedTicket;
    if (ticket == null) return;
    setState(() => _loading = true);
    try {
      await ref
          .read(adminQueueRepositoryProvider)
          .startServingQueue(ticket.id);
      if (!mounted) return;
      NotificationService.instance.showSuccess(
        context,
        'Tiket ${DateFormatter.formatQueueNumber(ticket.queueNumber)} diverifikasi & mulai dilayani.',
      );
      context.pop();
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Verifikasi QR Tiket Pelanggan'),
        actions: [
          IconButton(
            tooltip: 'Lampu Flash',
            icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
            onPressed: () async {
              await _scannerCtrl.toggleTorch();
              if (mounted) setState(() => _torchOn = !_torchOn);
            },
          ),
          IconButton(
            tooltip: 'Ganti Kamera',
            icon: const Icon(Icons.cameraswitch_outlined),
            onPressed: () => _scannerCtrl.switchCamera(),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  MobileScanner(
                    controller: _scannerCtrl,
                    onDetect: (capture) {
                      for (final barcode in capture.barcodes) {
                        final val = barcode.rawValue;
                        if (val != null && val.isNotEmpty) {
                          _lookupCode(val);
                          break;
                        }
                      }
                    },
                    errorBuilder: (_, error, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Kamera tidak aktif (${error.errorCode.name}). Masukkan nomor antrean (misal A-01) atau ID tiket di bawah.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: Container(
                      width: 230,
                      height: 230,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.secondaryGold,
                          width: 3,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _codeCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Masukkan nomor (A-01) atau UUID tiket',
                              ),
                              onSubmitted: _lookupCode,
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 96,
                            child: ElevatedButton(
                              onPressed: _loading
                                  ? null
                                  : () => _lookupCode(_codeCtrl.text),
                              child: const Text('Cek'),
                            ),
                          ),
                        ],
                      ),
                      if (_verifiedTicket != null) ...[
                        const SizedBox(height: 12),
                        Card(
                          color: AppColors.softGold.withValues(alpha: 0.45),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      DateFormatter.formatQueueNumber(
                                        _verifiedTicket!.queueNumber,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.primaryMaroon,
                                      ),
                                    ),
                                    QueueStatusBadge(
                                      status: _verifiedTicket!.status,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _verifiedTicket!.customerName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ElevatedButton.icon(
                                  onPressed: _loading ? null : _verifyAndServe,
                                  icon: const Icon(Icons.verified_user),
                                  label:
                                      const Text('Verifikasi & Mulai Layani'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
