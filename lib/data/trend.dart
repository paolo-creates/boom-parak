import '../core/format.dart';
import '../core/manila_time.dart';
import 'models.dart';

String _hour(int h) {
  final hh = h % 12 == 0 ? 12 : h % 12;
  return '$hh ${h < 12 ? 'AM' : 'PM'}';
}

/// Groups sales into chart bars: hours for today, days for week/month, months for all time.
List<TrendBucket> buildTrend(
    List<SaleSummary> sales, ReportPeriod period, DateTime now) {
  now = manilaTime(now);
  switch (period) {
    case ReportPeriod.today:
      {
        final v = List<double>.filled(24, 0);
        for (final s in sales) {
          v[manilaTime(s.time).hour] += s.total;
        }
        return [
          for (var h = 0; h < 24; h++)
            TrendBucket(h % 3 == 0 ? _hour(h) : '', v[h])
        ];
      }

    case ReportPeriod.week:
    case ReportPeriod.month30:
    case ReportPeriod.thisMonth:
      {
        final today = DateTime.utc(now.year, now.month, now.day);
        final first = period == ReportPeriod.week
            ? DateTime.utc(now.year, now.month, now.day - 6)
            : period == ReportPeriod.month30
                ? DateTime.utc(now.year, now.month, now.day - 29)
                : DateTime.utc(now.year, now.month, 1);
        final n = today.difference(first).inDays + 1;
        final v = List<double>.filled(n, 0);
        for (final s in sales) {
          final wall = manilaTime(s.time);
          final d = DateTime.utc(wall.year, wall.month, wall.day);
          final i = d.difference(first).inDays;
          if (i >= 0 && i < n) v[i] += s.total;
        }
        return [
          for (var i = 0; i < n; i++)
            TrendBucket(
              period == ReportPeriod.week
                  ? weekdayShort(
                      DateTime.utc(first.year, first.month, first.day + i))
                  : (i % 5 == 0 || i == n - 1)
                      ? '${DateTime.utc(first.year, first.month, first.day + i).day}'
                      : '',
              v[i],
            )
        ];
      }

    case ReportPeriod.all:
      {
        if (sales.isEmpty) return const [];
        var earliest = manilaTime(sales.first.time);
        for (final s in sales) {
          final wall = manilaTime(s.time);
          if (wall.isBefore(earliest)) earliest = wall;
        }
        var months =
            (now.year - earliest.year) * 12 + now.month - earliest.month + 1;
        if (months > 12) months = 12;
        final startIndex = now.year * 12 + now.month - 1 - (months - 1);
        final v = List<double>.filled(months, 0);
        for (final s in sales) {
          final wall = manilaTime(s.time);
          final i = wall.year * 12 + wall.month - 1 - startIndex;
          if (i >= 0 && i < months) v[i] += s.total;
        }
        return [
          for (var i = 0; i < months; i++)
            TrendBucket(
                monthShort(DateTime.utc(
                    (startIndex + i) ~/ 12, (startIndex + i) % 12 + 1)),
                v[i])
        ];
      }
  }
}

class DayTotal {
  final DateTime day;
  final double total;
  final int count;
  const DayTotal(this.day, this.total, this.count);
}

/// One entry per day for the last [days] days, ending today (oldest first).
List<DayTotal> buildDaily(List<SaleSummary> sales, DateTime now, int days) {
  now = manilaTime(now);
  final first = DateTime.utc(now.year, now.month, now.day - (days - 1));
  final totals = List<double>.filled(days, 0);
  final counts = List<int>.filled(days, 0);
  for (final s in sales) {
    final wall = manilaTime(s.time);
    final d = DateTime.utc(wall.year, wall.month, wall.day);
    final i = d.difference(first).inDays;
    if (i >= 0 && i < days) {
      totals[i] += s.total;
      counts[i]++;
    }
  }
  return [
    for (var i = 0; i < days; i++)
      DayTotal(DateTime.utc(first.year, first.month, first.day + i), totals[i],
          counts[i])
  ];
}
