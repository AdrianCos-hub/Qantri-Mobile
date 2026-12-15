import 'thermal_printer_service.dart';

class _WebThermalPrinterService implements ThermalPrinterService {
  @override
  bool get isNativeSupported => false;

  @override
  Future<bool> isBluetoothEnabled() async => false;

  @override
  Future<bool> isConnected() async => false;

  @override
  Future<List<ThermalPrinterDevice>> getBondedDevices() async => const [];

  @override
  Future<void> connect(ThermalPrinterDevice device) async {
    throw UnsupportedError(
      'Printer Bluetooth ESC/POS hanya tersedia di aplikasi mobile Android/iOS.',
    );
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> printQueueTicket58mm({
    required String storeName,
    required String queueCode,
    required String customerName,
    required String ticketId,
    required String formattedDateTime,
    String? serviceName,
  }) async {
    throw UnsupportedError(
      'Cetak langsung printer thermal Bluetooth tersedia pada perangkat Android/iOS.',
    );
  }
}

ThermalPrinterService createThermalPrinterService() =>
    _WebThermalPrinterService();
