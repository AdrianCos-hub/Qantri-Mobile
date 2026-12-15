import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/thermal_printer_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/admin_queue_entity.dart';

class ThermalPrinterModal extends StatefulWidget {
  final AdminQueueEntity queue;
  final String storeName;

  const ThermalPrinterModal({
    super.key,
    required this.queue,
    required this.storeName,
  });

  @override
  State<ThermalPrinterModal> createState() => _ThermalPrinterModalState();
}

class _ThermalPrinterModalState extends State<ThermalPrinterModal> {
  late final ThermalPrinterService _printerService;
  List<ThermalPrinterDevice> _devices = [];
  ThermalPrinterDevice? _selectedDevice;
  bool _scanning = false;
  bool _connected = false;
  bool _printing = false;

  @override
  void initState() {
    super.initState();
    _printerService = ThermalPrinterService.create();
    if (_printerService.isNativeSupported) {
      _refreshPrinters();
    }
  }

  Future<void> _refreshPrinters() async {
    setState(() => _scanning = true);
    try {
      final isConn = await _printerService.isConnected();
      final list = await _printerService.getBondedDevices();
      if (!mounted) return;
      setState(() {
        _connected = isConn;
        _devices = list;
        if (_selectedDevice == null && list.isNotEmpty) {
          _selectedDevice = list.first;
        }
      });
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showWarning(
        context,
        'Gagal memindai printer Bluetooth: $e',
      );
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _connectSelected() async {
    final device = _selectedDevice;
    if (device == null) return;
    setState(() => _scanning = true);
    try {
      await _printerService.connect(device);
      final isConn = await _printerService.isConnected();
      if (!mounted) return;
      setState(() => _connected = isConn);
      NotificationService.instance.showSuccess(
        context,
        'Terhubung ke printer ${device.name}.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(
        context,
        'Gagal menghubungkan printer: $e',
      );
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _printReceipt() async {
    final code = DateFormatter.formatQueueNumber(
      widget.queue.queueNumber,
      prefix: widget.queue.servicePrefix,
    );
    if (!_printerService.isNativeSupported) {
      NotificationService.instance.showWarning(
        context,
        'Pratinjau 58mm siap. Cetak Bluetooth ESC/POS aktif saat dijalankan di Android/iOS.',
      );
      return;
    }

    setState(() => _printing = true);
    try {
      if (!_connected && _selectedDevice != null) {
        await _printerService.connect(_selectedDevice!);
      }
      await _printerService.printQueueTicket58mm(
        storeName: widget.storeName,
        queueCode: code,
        customerName: widget.queue.customerName,
        ticketId: widget.queue.id,
        formattedDateTime: DateFormatter.formatDateTimeId(widget.queue.createdAt),
        serviceName: widget.queue.serviceName,
      );
      if (!mounted) return;
      Navigator.pop(context);
      NotificationService.instance.showSuccess(
        context,
        'Struk antrean $code berhasil dicetak ke printer thermal.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(
        context,
        'Gagal mencetak struk: $e',
      );
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = DateFormatter.formatQueueNumber(
      widget.queue.queueNumber,
      prefix: widget.queue.servicePrefix,
    );
    return AlertDialog(
      title: const Text('Struk Antrean 58mm', textAlign: TextAlign.center),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Pratinjau Struk 58mm
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.storeName.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const Text(
                      AppConstants.appName,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Divider(height: 18),
                    const Text(
                      'NOMOR ANTREAN',
                      style: TextStyle(fontSize: 11, letterSpacing: 1),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      code,
                      style: const TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primaryMaroon,
                      ),
                    ),
                    Text(
                      widget.queue.customerName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    if (widget.queue.serviceName != null)
                      Text(
                        widget.queue.serviceName!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    const SizedBox(height: 10),
                    QrImageView(
                      data: widget.queue.id,
                      size: 110,
                      backgroundColor: Colors.white,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      DateFormatter.formatDateTimeId(widget.queue.createdAt),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Panel Printer Bluetooth (Android / iOS)
              if (_printerService.isNativeSupported) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _connected
                                ? Icons.bluetooth_connected
                                : Icons.bluetooth_searching,
                            size: 18,
                            color: _connected
                                ? AppColors.success
                                : AppColors.primaryMaroon,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _connected
                                  ? 'Printer Terhubung'
                                  : 'Printer Thermal Bluetooth',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Pindai Ulang Printer',
                            onPressed: _scanning ? null : _refreshPrinters,
                            icon: const Icon(Icons.refresh, size: 18),
                          ),
                        ],
                      ),
                      if (_devices.isEmpty)
                        const Text(
                          'Belum ada printer Bluetooth terpasang (paired). Pasangkan printer 58mm Anda di Pengaturan Bluetooth perangkat.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        )
                      else ...[
                        DropdownButtonFormField<ThermalPrinterDevice>(
                          initialValue: _selectedDevice,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Pilih Printer',
                            isDense: true,
                          ),
                          items: _devices
                              .map(
                                (d) => DropdownMenuItem(
                                  value: d,
                                  child: Text(
                                    '${d.name} (${d.address})',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setState(() => _selectedDevice = v),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 38),
                          ),
                          onPressed: _scanning ? null : _connectSelected,
                          icon: const Icon(Icons.link, size: 16),
                          label: Text(
                            _connected ? 'Hubungkan Ulang' : 'Hubungkan Printer',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ] else
                const Text(
                  'Mode Pratinjau Web: hubungkan printer thermal 58mm melalui aplikasi Android/iOS.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _printing ? null : () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
        SizedBox(
          width: 155,
          child: ElevatedButton.icon(
            onPressed: _printing ? null : _printReceipt,
            icon: const Icon(Icons.print, size: 17),
            label: Text(_printing ? 'Mencetak...' : 'Cetak 58mm'),
          ),
        ),
      ],
    );
  }
}
