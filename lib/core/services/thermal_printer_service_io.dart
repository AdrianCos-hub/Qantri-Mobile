import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'thermal_printer_service.dart';

class _NativeThermalPrinterService implements ThermalPrinterService {
  BlueThermalPrinter get _printer => BlueThermalPrinter.instance;

  @override
  bool get isNativeSupported => true;

  @override
  Future<bool> isBluetoothEnabled() async {
    return (await _printer.isOn) ?? false;
  }

  @override
  Future<bool> isConnected() async {
    return (await _printer.isConnected) ?? false;
  }

  @override
  Future<List<ThermalPrinterDevice>> getBondedDevices() async {
    final devices = await _printer.getBondedDevices();
    return devices
        .map(
          (d) => ThermalPrinterDevice(
            name: d.name ?? 'Printer Bluetooth',
            address: d.address ?? '',
            type: d.type,
          ),
        )
        .where((d) => d.address.isNotEmpty)
        .toList();
  }

  @override
  Future<void> connect(ThermalPrinterDevice device) async {
    final nativeDevice = BluetoothDevice(device.name, device.address);
    final connected = await _printer.isConnected ?? false;
    if (connected) {
      await _printer.disconnect();
    }
    await _printer.connect(nativeDevice);
  }

  @override
  Future<void> disconnect() async {
    await _printer.disconnect();
  }

  @override
  Future<void> printQueueTicket58mm({
    required String storeName,
    required String queueCode,
    required String customerName,
    required String ticketId,
    required String formattedDateTime,
    String? serviceName,
  }) async {
    final connected = await isConnected();
    if (!connected) {
      throw StateError('Printer thermal Bluetooth belum terhubung.');
    }

    // ESC/POS 58mm alignment: 0=left, 1=center, 2=right
    // size: 0=normal, 1=normal-bold, 2=medium-bold, 3=large-bold
    await _printer.printNewLine();
    await _printer.printCustom(storeName.toUpperCase(), 2, 1);
    await _printer.printCustom('Qantri - Sistem Antrean Digital', 0, 1);
    await _printer.printCustom('--------------------------------', 0, 1);
    await _printer.printCustom('NOMOR ANTREAN', 1, 1);
    await _printer.printCustom(queueCode, 3, 1);
    await _printer.printNewLine();
    await _printer.printCustom(customerName, 1, 1);
    if (serviceName != null && serviceName.isNotEmpty) {
      await _printer.printCustom(serviceName, 0, 1);
    }
    await _printer.printNewLine();
    await _printer.printQRcode(ticketId, 180, 180, 1);
    await _printer.printNewLine();
    await _printer.printCustom(formattedDateTime, 0, 1);
    await _printer.printCustom('Mohon menunggu panggilan kasir.', 0, 1);
    await _printer.printCustom('--------------------------------', 0, 1);
    await _printer.printNewLine();
    await _printer.printNewLine();
    await _printer.paperCut();
  }
}

ThermalPrinterService createThermalPrinterService() =>
    _NativeThermalPrinterService();
