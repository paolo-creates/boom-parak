/// Manila uses UTC+8 year-round. The returned UTC value represents wall-clock
/// fields for display and calendar grouping only, not the original instant.
DateTime manilaTime(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 8));

/// The actual UTC instant at the start of a Manila calendar day.
DateTime manilaDayStart(DateTime instant, {int dayOffset = 0}) {
  final wall = manilaTime(instant);
  return DateTime.utc(wall.year, wall.month, wall.day + dayOffset)
      .subtract(const Duration(hours: 8));
}

/// The actual UTC instant at the start of a Manila calendar month.
DateTime manilaMonthStart(DateTime instant) {
  final wall = manilaTime(instant);
  return DateTime.utc(wall.year, wall.month).subtract(const Duration(hours: 8));
}

/// Supabase timestamps with no explicit offset are treated as UTC.
DateTime parseSaleTimestamp(String value) {
  final hasOffset = RegExp(r'(?:[zZ]|[+-]\d{2}(?::?\d{2})?)$').hasMatch(value);
  return DateTime.parse(hasOffset ? value : '${value}Z').toUtc();
}

bool inSaleRange(DateTime time, {DateTime? start, DateTime? end}) =>
    (start == null || !time.isBefore(start)) &&
    (end == null || time.isBefore(end));
