import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/admin_queue_entity.dart';

class ThermalPrinterModal extends StatefulWidget {
  final AdminQueueEntity? queue;
  final String storeName;
  final VoidCallback? onPrintSuccess;

  const ThermalPrinterModal({
    super.key,
    this.queue,
    this.storeName = 'Barber Barokah Premium',
    this.onPrintSuccess,
  });

  @override
  State<ThermalPrinterModal> createState() => _ThermalPrinterModalState();
}

class _ThermalPrinterModalState extends State<ThermalPrinterModal> {
  final BlueThermalPrinter bluetooth = BlueThermalPrinter.instance;
  List<BluetoothDevice> _devices = [];
  BluetoothDevice? _selectedDevice;
  bool _isLoading = true;
  bool _isPrinting = false;

  @override
  void initState() {
    super.initState();
    _initBluetooth();
  }

  Future<void> _initBluetooth() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final devices = await bluetooth.getBondedDevices();
      if (mounted) {
        setState(() {
          _devices = devices;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _connectAndPrint() async {
    if (_selectedDevice == null) return;
    setState(() => _isPrinting = true);

    try {
      final isConnected = await bluetooth.isConnected ?? false;
      if (!isConnected) {
        await bluetooth.connect(_selectedDevice!);
      }

      final q = widget.queue;
      final now = q?.createdAt ?? DateTime.now();
      final dateStr =
          '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
      final timeStr =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

      bluetooth.printCustom(widget.storeName.toUpperCase(), 2, 1);
      bluetooth.printCustom('Tanggal: $dateStr  Jam: $timeStr', 1, 1);
      bluetooth.printCustom('--------------------------------', 1, 1);
      bluetooth.printNewLine();
      bluetooth.printCustom('NOMOR ANTREAN', 1, 1);
      bluetooth.printCustom(q?.formattedQueueNumber ?? 'A-01', 4, 1);
      if (q != null) {
        bluetooth.printCustom('Pelanggan: ${q.customerName}', 1, 1);
        if (q.serviceName != null) {
          bluetooth.printCustom('Layanan: ${q.serviceName}', 1, 1);
        }
        bluetooth.printNewLine();
        bluetooth.printQRcode(q.id, 200, 200, 1);
      }
      bluetooth.printNewLine();
      bluetooth.printCustom('Terima Kasih Telah Mengantre', 1, 1);
      bluetooth.printNewLine();
      bluetooth.paperCut();

      if (mounted) {
        widget.onPrintSuccess?.call();
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Struk antrean berhasil dikirim ke printer thermal!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mencetak: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  void _simulatePrintPreview() {
    widget.onPrintSuccess?.call();
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Simulasi cetak struk ${widget.queue?.formattedQueueNumber ?? "A-01"} berhasil (Mode Preview Web/Desktop).',
        ),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.queue;
    final now = q?.createdAt ?? DateTime.now();
    final dateStr =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.print, color: AppColors.primary),
          SizedBox(width: 8),
          Text('Cetak Struk Thermal'),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Preview Struk Fisik 58mm
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  Text(
                    widget.storeName.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  Text(
                    '$dateStr  $timeStr',
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                  const Divider(),
                  const Text('NOMOR ANTREAN', style: TextStyle(fontSize: 10)),
                  Text(
                    q?.formattedQueueNumber ?? 'A-01',
                    style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900),
                  ),
                  if (q != null) ...[
                    Text(q.customerName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    if (q.serviceName != null)
                      Text(
                        q.serviceName!,
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                      ),
                    const SizedBox(height: 8),
                    QrImageView(
                      data: q.id,
                      version: QrVersions.auto,
                      size: 85,
                      backgroundColor: Colors.white,
                    ),
                  ],
                  const SizedBox(height: 6),
                  const Text(
                    'Terima kasih telah mengantre',
                    style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Pilihan Perangkat Bluetooth
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_devices.isEmpty)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Text(
                  kIsWeb || defaultTargetPlatform != TargetPlatform.android
                      ? 'Printer Bluetooth hanya aktif di perangkat Android fisik. Gunakan "Simulasi Cetak" di mode preview.'
                      : 'Tidak ada perangkat printer Bluetooth terpasang (paired). Pastikan Bluetooth aktif.',
                  style: TextStyle(fontSize: 11, color: Colors.amber.shade900),
                ),
              )
            else
              DropdownButtonFormField<BluetoothDevice>(
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Pilih Printer Bluetooth (58mm/80mm)',
                  border: OutlineInputBorder(),
                ),
                initialValue: _selectedDevice,
                items: _devices.map((device) {
                  return DropdownMenuItem(
                    value: device,
                    child: Text(device.name ?? 'Unknown Printer'),
                  );
                }).toList(),
                onChanged: (device) => setState(() => _selectedDevice = device),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isPrinting ? null : () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
        if (_devices.isEmpty)
          ElevatedButton.icon(
            onPressed: _simulatePrintPreview,
            icon: const Icon(Icons.print_outlined, size: 18),
            label: const Text('Simulasi Cetak'),
          )
        else
          ElevatedButton.icon(
            onPressed: (_selectedDevice != null && !_isPrinting) ? _connectAndPrint : null,
            icon: const Icon(Icons.print, size: 18),
            label: Text(_isPrinting ? 'Mencetak...' : 'Hubungkan & Cetak'),
          ),
      ],
    );
  }
}
