import 'constants.dart';
import 'manila_time.dart';

double round2(double v) => (v * 100).roundToDouble() / 100;

String _group(String whole) =>
    whole.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');

String money(double v) {
  final neg = v < -0.004;
  final parts = v.abs().toStringAsFixed(2).split('.');
  return '${neg ? '-' : ''}$kCurrency${_group(parts[0])}.${parts[1]}';
}

String receiptMoney(double v) =>
    money(v).replaceFirst(kCurrency, kReceiptCurrency);

/// Compact amount for chart labels: 950, 1.2k, 3.4M.
String moneyShort(double v) {
  if (v >= 1000000) return '$kCurrency${(v / 1000000).toStringAsFixed(1)}M';
  if (v >= 10000) return '$kCurrency${(v / 1000).toStringAsFixed(0)}k';
  if (v >= 1000) return '$kCurrency${(v / 1000).toStringAsFixed(1)}k';
  return '$kCurrency${v.toStringAsFixed(0)}';
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec'
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String monthShort(DateTime d) => _months[d.month - 1];
String weekdayShort(DateTime d) => _weekdays[d.weekday - 1];
String dateLabel(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
String timeLabel(DateTime d) =>
    '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
String dateTimeLabel(DateTime d) {
  final wall = manilaTime(d);
  return '${dateLabel(wall)}, ${timeLabel(wall)}';
}

String plural(int n, String one, [String? many]) =>
    n == 1 ? '$n $one' : '$n ${many ?? '${one}s'}';

/// "12" for whole numbers, "12.5" otherwise.
String plainNum(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

/// Friendly ticket number shown to people, for example TX-1001.
String saleCode(int id) => 'TX-${1000 + id}';
