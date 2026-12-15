import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  static String formatQueueNumber(int number, {String prefix = 'A'}) {
    return '$prefix-${number.toString().padLeft(2, '0')}';
  }

  static String formatRupiah(num amount) {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  static String formatDateId(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('dd/MM/yyyy', 'id_ID').format(dt.toLocal());
  }

  static String formatDateLongId(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('dd MMM yyyy', 'id_ID').format(dt.toLocal());
  }

  static String formatTimeId(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('HH:mm', 'id_ID').format(dt.toLocal());
  }

  static String formatDateTimeId(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('dd/MM/yyyy HH:mm', 'id_ID').format(dt.toLocal());
  }

  static String formatDbDate(DateTime dt) {
    return DateFormat('yyyy-MM-dd').format(dt);
  }

  static String getDayNameId(int dayOfWeek) {
    const names = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    if (dayOfWeek >= 1 && dayOfWeek <= 7) {
      return names[dayOfWeek - 1];
    }
    return 'Hari $dayOfWeek';
  }

  static bool isTimeWithinWindow({
    required String openTime,
    required String cutoffTime,
    required bool isClosed,
  }) {
    if (isClosed) return false;
    final now = DateTime.now();
    final openParts = openTime.split(':');
    final cutParts = cutoffTime.split(':');
    if (openParts.length < 2 || cutParts.length < 2) return false;

    final openDt = DateTime(
      now.year,
      now.month,
      now.day,
      int.tryParse(openParts[0]) ?? 0,
      int.tryParse(openParts[1]) ?? 0,
    );
    final cutDt = DateTime(
      now.year,
      now.month,
      now.day,
      int.tryParse(cutParts[0]) ?? 23,
      int.tryParse(cutParts[1]) ?? 59,
    );
    return !now.isBefore(openDt) && !now.isAfter(cutDt);
  }
}
