import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/manila_time.dart';
import '../../core/shop_clock.dart';
import '../../core/theme.dart';
import '../../data/database.dart';
import '../../data/trend.dart';
import '../../widgets/ui.dart';

/// Last 7 days side by side, each day compared with the day before it,
/// and the whole week compared with the 7 days before that.
class WeekCompare extends StatefulWidget {
  final int version; // changes whenever stored data changes
  const WeekCompare({super.key, required this.version});

  @override
  State<WeekCompare> createState() => _WeekCompareState();
}

class _WeekCompareState extends State<WeekCompare> {
  late Future<List<DayTotal>> _future = _load();
  List<DayTotal>? _last;

  Future<List<DayTotal>> _load() async {
    final now = ShopClock.now();
    final sales = await DatabaseHelper.instance.getSales(
      start: manilaDayStart(now, dayOffset: -13),
      end: manilaDayStart(now, dayOffset: 1),
    );
    return buildDaily(sales, now, 14);
  }

  @override
  void didUpdateWidget(covariant WeekCompare old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _future = _load();
  }

  Widget _stat(String label, Widget value) => Padding(
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Label(label),
          const SizedBox(height: 4),
          value,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<List<DayTotal>>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasData) _last = snap.data;
        final data = snap.data ?? _last;
        if (data == null) {
          return Panel(
            child: SizedBox(
                height: 200,
                child:
                    Center(child: CircularProgressIndicator(color: c.accent))),
          );
        }

        final prev = data.sublist(0, 7);
        final week = data.sublist(7);
        final total = week.fold<double>(0, (a, d) => a + d.total);
        final prevTotal = prev.fold<double>(0, (a, d) => a + d.total);
        final maxV = week.fold<double>(0, (a, d) => d.total > a ? d.total : a);
        final bestIdx = maxV > 0 ? week.indexWhere((d) => d.total == maxV) : -1;
        final pct =
            prevTotal > 0 ? (total - prevTotal) / prevTotal * 100 : null;

        return Panel(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            LayoutBuilder(builder: (context, box) {
              final heading = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Last 7 days, day by day',
                        style: sans(17, w: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('Each day is compared with the day before it.',
                        style: sans(13, color: c.muted)),
                  ]);
              final stats = Wrap(spacing: 16, runSpacing: 12, children: [
                _stat('7-day total',
                    Text(money(total), style: mono(20, w: FontWeight.w800))),
                _stat(
                    'Daily average',
                    Text(money(total / 7),
                        style: mono(20, w: FontWeight.w800))),
                _stat(
                    'Vs previous 7 days',
                    pct == null
                        ? Text('Nothing to compare yet',
                            style: sans(13.5, color: c.muted))
                        : Tag(
                            '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(0)}%',
                            kind: pct >= 0 ? TagKind.success : TagKind.danger,
                            isMono: true)),
              ]);
              if (box.maxWidth < 760) {
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      heading,
                      const SizedBox(height: 14),
                      stats,
                    ]);
              }
              return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: heading),
                    Flexible(child: stats),
                  ]);
            }),
            const SizedBox(height: 16),
            SizedBox(
              height: context.u(300),
              child: LayoutBuilder(builder: (context, box) {
                final width =
                    box.maxWidth < 770 ? 110.0 : (box.maxWidth - 60) / 7;
                return ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 7,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => SizedBox(
                      width: width,
                      child: _DayCard(
                        day: week[i],
                        before: data[6 + i],
                        frac: maxV > 0 ? week[i].total / maxV : 0,
                        isToday: i == 6,
                        isBest: i == bestIdx,
                      )),
                );
              }),
            ),
          ]),
        );
      },
    );
  }
}

class _DayCard extends StatelessWidget {
  final DayTotal day;
  final DayTotal before;
  final double frac;
  final bool isToday;
  final bool isBest;
  const _DayCard({
    required this.day,
    required this.before,
    required this.frac,
    required this.isToday,
    required this.isBest,
  });

  Widget _change(AppColors c) {
    if (before.total <= 0 || day.total <= 0) {
      return Text(day.total <= 0 ? '' : 'New',
          style: sans(12.5, color: c.muted));
    }
    final pct = (day.total - before.total) / before.total * 100;
    final up = pct >= 0;
    final color = up ? c.success : c.accent;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
          size: 14, color: color),
      const SizedBox(width: 2),
      Text('${pct.abs().toStringAsFixed(0)}%',
          style: mono(12.5, w: FontWeight.w700, color: color)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final empty = day.total <= 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
      decoration: BoxDecoration(
        color: isToday ? c.accentSoft : c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isToday ? c.accent : c.border, width: isToday ? 1.5 : 1),
      ),
      child: Column(children: [
        Text(isToday ? 'Today' : weekdayShort(day.day),
            style: sans(14, w: FontWeight.w700)),
        Text('${day.day.day} ${monthShort(day.day)}',
            style: sans(12, color: c.muted)),
        const SizedBox(height: 8),
        Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: empty ? .02 : frac.clamp(.04, 1.0).toDouble(),
              widthFactor: .56,
              child: Container(
                decoration: BoxDecoration(
                  color: empty
                      ? c.border
                      : (isBest ? c.accent : tint(c.accent, .32)),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(8)),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(empty ? '—' : money(day.total),
              style:
                  mono(14, w: FontWeight.w800, color: empty ? c.muted : null)),
        ),
        Text(plural(day.count, 'sale'), style: sans(12, color: c.muted)),
        const SizedBox(height: 4),
        SizedBox(height: 20, child: Center(child: _change(c))),
        SizedBox(
          height: 24,
          child: isBest
              ? Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                        color: c.ink, borderRadius: BorderRadius.circular(8)),
                    child: Text('Best day',
                        style: sans(11, w: FontWeight.w800, color: c.onInk)),
                  ),
                )
              : null,
        ),
      ]),
    );
  }
}
