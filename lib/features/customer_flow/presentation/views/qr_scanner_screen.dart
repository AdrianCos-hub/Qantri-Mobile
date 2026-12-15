import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../../core/theme/app_colors.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final TextEditingController _manualCtrl = TextEditingController();
  late final MobileScannerController _scannerCtrl;
  bool _navigated = false;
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
    _manualCtrl.dispose();
    _scannerCtrl.dispose();
    super.dispose();
  }

  void _resolveAndOpenSlug(String rawValue) {
    if (_navigated) return;
    var slug = rawValue.trim();
    if (slug.isEmpty) return;

    if (slug.contains('/toko/')) {
      slug = slug.split('/toko/').last.replaceAll('/', '').trim();
    } else if (slug.startsWith('http://') || slug.startsWith('https://')) {
      final uri = Uri.tryParse(slug);
      if (uri != null) {
        final idx = uri.pathSegments.indexOf('toko');
        if (idx != -1 && idx + 1 < uri.pathSegments.length) {
          slug = uri.pathSegments[idx + 1];
        } else if (uri.pathSegments.isNotEmpty) {
          slug = uri.pathSegments.last;
        }
      }
    }

    if (slug.isEmpty) return;
    _navigated = true;
    context.pushReplacement('/toko/$slug');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/customer'),
        ),
        title: const Text('Pindai QR Merchant'),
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
                        final raw = barcode.rawValue;
                        if (raw != null && raw.isNotEmpty) {
                          _resolveAndOpenSlug(raw);
                          break;
                        }
                      }
                    },
                    errorBuilder: (context, error, _) {
                      return Container(
                        color: const Color(0xFF121212),
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.videocam_off_outlined,
                                size: 48,
                                color: Colors.white54,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Kamera tidak dapat diakses (${error.errorCode.name}). Izinkan akses kamera atau masukkan link/slug merchant di bawah.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  IgnorePointer(
                    child: Container(
                      width: 240,
                      height: 240,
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
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Arahkan kamera ke QR Code Merchant Qantri atau masukkan tautan / slug toko secara manual:',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _manualCtrl,
                              decoration: const InputDecoration(
                                hintText: 'qantri.app/toko/slug-toko',
                              ),
                              onSubmitted: _resolveAndOpenSlug,
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 108,
                            child: ElevatedButton(
                              onPressed: () =>
                                  _resolveAndOpenSlug(_manualCtrl.text),
                              child: const Text('Buka Toko'),
                            ),
                          ),
                        ],
                      ),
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
