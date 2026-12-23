import 'package:flutter_test/flutter_test.dart';
import 'package:pos_2l/core/format.dart';
import 'package:pos_2l/core/manila_time.dart';
import 'package:pos_2l/data/models.dart';
import 'package:pos_2l/data/trend.dart';

SaleSummary saleAt(DateTime time) => SaleSummary(
      id: 1,
      subtotal: 100,
      discount: 0,
      discountLabel: '',
      total: 100,
      cash: 100,
      change: 0,
      method: 'cash',
      time: time,
      items: 1,
    );

void main() {
  test('Manila today starts at 16:00 UTC on the preceding date', () {
    final now = DateTime.utc(2026, 12, 21, 16, 15);
    final range = ReportPeriod.today.range(now);
    expect(range.start, DateTime.utc(2026, 12, 21, 16));
    expect(range.end, DateTime.utc(2026, 12, 22, 16));
    expect(dateTimeLabel(now), '22 Dec 2026, 12:15 AM');
  });

  test('Month and week ranges use Manila dates across year boundaries', () {
    final now = DateTime.utc(2026, 12, 31, 17);
    expect(ReportPeriod.thisMonth.range(now).start,
        DateTime.utc(2026, 12, 31, 16));
    expect(ReportPeriod.week.range(now).start, DateTime.utc(2026, 12, 25, 16));
    expect(manilaDayStart(now, dayOffset: 1), DateTime.utc(2027, 1, 1, 16));
  });

  test('Reports group sales by Manila hour and day', () {
    final now = DateTime.utc(2026, 12, 21, 18);
    final sales = [
      saleAt(DateTime.utc(2026, 12, 21, 15, 59)),
      saleAt(DateTime.utc(2026, 12, 21, 16, 1)),
    ];
    final hourly = buildTrend(sales, ReportPeriod.today, now);
    expect(hourly[0].value, 100);
    final daily = buildDaily(sales, now, 2);
    expect(daily[0].total, 100);
    expect(daily[1].total, 100);
  });

  test('All periods include their start and exclude the next day', () {
    final now = DateTime.utc(2026, 12, 22, 10);
    for (final period in [
      ReportPeriod.today,
      ReportPeriod.week,
      ReportPeriod.month30,
      ReportPeriod.thisMonth,
    ]) {
      final range = period.range(now);
      expect(inSaleRange(range.start!, start: range.start, end: range.end),
          isTrue);
      expect(
          inSaleRange(range.start!.subtract(const Duration(seconds: 1)),
              start: range.start, end: range.end),
          isFalse);
      expect(
          inSaleRange(range.end!, start: range.start, end: range.end), isFalse);
    }
  });

  test('Database timestamps and 12-hour Manila labels are consistent', () {
    final utc = parseSaleTimestamp('2026-12-22T08:41:00+00:00');
    expect(parseSaleTimestamp('2026-12-22T08:41:00'), utc);
    expect(dateTimeLabel(utc), '22 Dec 2026, 4:41 PM');
    expect(
        dateTimeLabel(DateTime.utc(2026, 12, 22, 4)), '22 Dec 2026, 12:00 PM');
  });

  test('December 22 sales appear in every current period', () {
    // Server time is December 22 in Manila, even if the tablet is a day behind.
    final serverNow = DateTime.utc(2026, 12, 22, 10);
    final sales = [
      parseSaleTimestamp('2026-12-22T08:41:00Z'),
      parseSaleTimestamp('2026-12-22T04:54:00Z'),
      parseSaleTimestamp('2026-12-22T04:48:00Z'),
      parseSaleTimestamp('2026-11-22T08:52:00Z'),
    ];
    for (final period in [
      ReportPeriod.today,
      ReportPeriod.week,
      ReportPeriod.month30,
      ReportPeriod.thisMonth,
    ]) {
      final range = period.range(serverNow);
      expect(
          sales
              .where((time) =>
                  inSaleRange(time, start: range.start, end: range.end))
              .length,
          3);
    }
  });
}
