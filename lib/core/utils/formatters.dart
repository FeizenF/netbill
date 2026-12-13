import 'package:intl/intl.dart';

/// Utilitas format mata uang Rupiah dan tanggal berbahasa Indonesia (id_ID).
class AppFormatters {
  AppFormatters._();

  static final NumberFormat _rupiahFormatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp',
    decimalDigits: 0,
  );

  /// Contoh output: `Rp150.000`
  static String rupiah(int amount) {
    return _rupiahFormatter.format(amount).replaceAll('\u00A0', '');
  }

  /// Contoh output: `13 Desember 2026`
  static String date(DateTime dateTime) {
    return DateFormat('d MMMM yyyy', 'id_ID').format(dateTime);
  }

  /// Contoh output: `13 Des 2026, 14.30`
  static String dateTime(DateTime dateTime) {
    return DateFormat('d MMM yyyy, HH.mm', 'id_ID').format(dateTime);
  }

  /// Contoh output: `Desember 2026` dari string periode `2026-12`
  static String periodLabel(String period) {
    final parts = period.split('-');
    if (parts.length != 2) return period;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year == null || month == null || month < 1 || month > 12) {
      return period;
    }
    return DateFormat('MMMM yyyy', 'id_ID').format(DateTime(year, month, 1));
  }

  /// Format periode standar untuk database: `YYYY-MM`
  static String toPeriodKey(DateTime dateTime) {
    final month = dateTime.month.toString().padLeft(2, '0');
    return '${dateTime.year}-$month';
  }

  /// Menghitung teks sisa hari hingga jatuh tempo.
  static String dueCountdown(DateTime dueDate, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    final target = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final diff = target.difference(today).inDays;

    if (diff > 1) return 'Sisa $diff hari';
    if (diff == 1) return 'Jatuh tempo besok';
    if (diff == 0) return 'Jatuh tempo hari ini';
    return 'Terlambat ${diff.abs()} hari';
  }
}
