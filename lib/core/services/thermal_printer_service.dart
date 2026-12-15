import 'thermal_printer_service_stub.dart'
    if (dart.library.io) 'thermal_printer_service_io.dart';

class ThermalPrinterDevice {
  final String name;
  final String address;
  final int type;

  const ThermalPrinterDevice({
    required this.name,
    required this.address,
    this.type = 0,
  });
}

abstract class ThermalPrinterService {
  static ThermalPrinterService create() => createThermalPrinterService();

  bool get isNativeSupported;
  Future<bool> isBluetoothEnabled();
  Future<bool> isConnected();
  Future<List<ThermalPrinterDevice>> getBondedDevices();
  Future<void> connect(ThermalPrinterDevice device);
  Future<void> disconnect();
  Future<void> printQueueTicket58mm({
    required String storeName,
    required String queueCode,
    required String customerName,
    required String ticketId,
    required String formattedDateTime,
    String? serviceName,
  });
}
