import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/manila_time.dart';
import '../../core/shop_clock.dart';
import '../../core/theme.dart';
import '../../data/database.dart';
import '../../data/models.dart';
import '../../data/trend.dart';
import '../../state/app_state.dart';
import '../../widgets/stagger.dart';
import '../../widgets/clock_warning.dart';
import '../../widgets/ui.dart';
import 'trend_chart.dart';
import 'week_compare.dart';

enum _Tab { all, best, slow, none }

enum _SortKey { name, units, revenue, profit }

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..forward();

  ReportPeriod _period = ReportPeriod.week;
  DateTime? _specificDate;
  _Tab _tab = _Tab.all;
  _SortKey _sort = _SortKey.units;
  bool _asc = false;

  Future<ReportData>? _future;
  String? _key;

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Future<ReportData> _data(int version) {
    final key =
        '${_period.index}-${_specificDate?.millisecondsSinceEpoch}-$version-${manilaDayStart(ShopClock.now()).millisecondsSinceEpoch}';
    if (key != _key || _future == null) {
      _key = key;
      final r = _specificDate == null
          ? _period.range(ShopClock.now())
          : DateRange(manilaDayStart(_specificDate!),
              manilaDayStart(_specificDate!, dayOffset: 1));
      _future = DatabaseHelper.instance.report(start: r.start, end: r.end);
    }
    return _future!;
  }

  void _setTab(_Tab t) {
    setState(() {
      _tab = t;
      switch (t) {
        case _Tab.all:
        case _Tab.best:
          _sort = _SortKey.units;
          _asc = false;
          break;
        case _Tab.slow:
          _sort = _SortKey.units;
          _asc = true;
          break;
        case _Tab.none:
          _sort = _SortKey.name;
          _asc = true;
          break;
      }
    });
  }

  void _sortBy(_SortKey k) {
    setState(() {
      if (_sort == k) {
        _asc = !_asc;
      } else {
        _sort = k;
        _asc = k == _SortKey.name;
      }
    });
  }

  List<ProductStat> _rows(ReportData d, List<Product> products) {
    final soldIds = d.stats.map((e) => e.productId).toSet();
    final all = <ProductStat>[
      ...d.stats,
      for (final p in products)
        if (!soldIds.contains(p.id))
          ProductStat(
              productId: p.id,
              name: p.name,
              category: p.category,
              units: 0,
              revenue: 0,
              cost: 0),
    ];

    List<ProductStat> list;
    switch (_tab) {
      case _Tab.all:
        list = all;
        break;
      case _Tab.best:
      case _Tab.slow:
        list = all.where((p) => p.units > 0).toList();
        break;
      case _Tab.none:
        list = all.where((p) => p.units == 0).toList();
        break;
    }

    int cmp(ProductStat a, ProductStat b) {
      int r;
      switch (_sort) {
        case _SortKey.name:
          r = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          break;
        case _SortKey.units:
          r = a.units.compareTo(b.units);
          break;
        case _SortKey.revenue:
          r = a.revenue.compareTo(b.revenue);
          break;
        case _SortKey.profit:
          r = a.profit.compareTo(b.profit);
          break;
      }
      if (r == 0) r = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return _asc ? r : -r;
    }

    list = [...list]..sort(cmp);
    if (_tab == _Tab.best || _tab == _Tab.slow) {
      if (list.length > 15) list = list.sublist(0, 15);
    }
    return list;
  }

  String get _caption {
    switch (_tab) {
      case _Tab.all:
        return 'Every product, including ones that did not sell in this period.';
      case _Tab.best:
        return 'Top sellers. Tap a column heading to rank by revenue or profit instead.';
      case _Tab.slow:
        return 'Sold at least once, lowest movers first. Consider a discount or a smaller restock.';
      case _Tab.none:
        return 'On your shelves but not sold at all in this period.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final version = s.dataVersion;

    return FutureBuilder<ReportData>(
      future: _data(version),
      builder: (context, snap) {
        if (snap.hasError) {
          return EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load reports',
            message: 'Check your connection. ${snap.error}',
            buttonLabel: 'Try again',
            onPressed: () => setState(() => _key = null),
          );
        }
        final d =
            snap.connectionState == ConnectionState.waiting ? null : snap.data;
        if (d == null) {
          return Center(
              child: CircularProgressIndicator(color: context.c.accent));
        }
        final rows = _rows(d, s.products);
        final maxUnits = rows.fold<int>(0, (a, p) => p.units > a ? p.units : a);
        final byId = {for (final p in s.products) p.id: p};
        final trend = buildTrend(d.sales,
            _specificDate == null ? _period : ReportPeriod.today,
            _specificDate ?? ShopClock.now());

        return CustomScrollView(slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
                MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
                20,
                MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
                40),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stagger(
                    anim: _intro,
                    start: 0,
                    child: const PageHeader(
                        title: 'Reports',
                        subtitle: 'What is selling and what is not'),
                  ),
                  const ClockWarning(),
                  const SizedBox(height: 16),
                  Stagger(
                    anim: _intro,
                    start: .06,
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final p in ReportPeriod.values)
                        Pill(
                            label: p.label,
                            selected: _specificDate == null && _period == p,
                            onTap: () => setState(() {
                              _specificDate = null;
                              _period = p;
                            })),
                      Pill(
                        label: _specificDate == null
                            ? 'Specific date'
                            : dateLabel(_specificDate!),
                        icon: Icons.calendar_today_outlined,
                        selected: _specificDate != null,
                        onTap: () async {
                          final now = manilaTime(ShopClock.now());
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _specificDate ?? now,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(now.year, now.month, now.day),
                          );
                          if (picked != null && mounted) {
                            setState(() => _specificDate = picked);
                          }
                        },
                      ),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  Stagger(
                    anim: _intro,
                    start: .1,
                    child: AdaptiveStats(children: [
                      _Kpi(
                          label: 'Revenue',
                          value: money(d.revenue),
                          sub: d.sales.isEmpty
                              ? 'No sales yet'
                              : 'Average sale ${money(d.avgSale)}',
                          tone: _KpiTone.success,
                          big: true),
                      _Kpi(
                          label: 'Profit',
                          value: money(d.profit),
                          sub: d.revenue > 0
                              ? '${(d.profit / d.revenue * 100).toStringAsFixed(0)}% of revenue'
                              : null),
                      _Kpi(label: 'Sales', value: '${d.sales.length}'),
                      _Kpi(label: 'Units sold', value: '${d.units}'),
                      _Kpi(
                          label: 'Discounts',
                          value: money(d.discounts),
                          warn: d.discounts > 0),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  Stagger(
                    anim: _intro,
                    start: .16,
                    child: LayoutBuilder(builder: (context, box) {
                      final chart = SizedBox(
                        height: 290,
                        child: Panel(
                          padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Sales over time',
                                    style: sans(17, w: FontWeight.w700)),
                                const SizedBox(height: 6),
                                Expanded(child: TrendChart(buckets: trend)),
                              ]),
                        ),
                      );
                      final categories = SizedBox(
                          height: 290, child: _CategoryCard(stats: d.stats));
                      if (box.maxWidth < 760) {
                        return Column(children: [
                          chart,
                          const SizedBox(height: 12),
                          categories
                        ]);
                      }
                      return Row(children: [
                        Expanded(flex: 6, child: chart),
                        const SizedBox(width: 14),
                        Expanded(flex: 4, child: categories),
                      ]);
                    }),
                  ),
                  const SizedBox(height: 18),
                  Stagger(
                    anim: _intro,
                    start: .2,
                    child: WeekCompare(version: version),
                  ),
                  const SizedBox(height: 30),
                  Stagger(
                    anim: _intro,
                    start: .24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Product performance',
                            style: sans(20, w: FontWeight.w800)),
                        const SizedBox(height: 12),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          Pill(
                              label: 'All products',
                              icon: Icons.list_rounded,
                              selected: _tab == _Tab.all,
                              onTap: () => _setTab(_Tab.all)),
                          Pill(
                              label: 'Best sellers',
                              icon: Icons.local_fire_department_outlined,
                              selected: _tab == _Tab.best,
                              onTap: () => _setTab(_Tab.best)),
                          Pill(
                              label: 'Slow movers',
                              icon: Icons.trending_down_rounded,
                              selected: _tab == _Tab.slow,
                              onTap: () => _setTab(_Tab.slow)),
                          Pill(
                              label: 'Not selling',
                              icon: Icons.block_rounded,
                              selected: _tab == _Tab.none,
                              onTap: () => _setTab(_Tab.none)),
                        ]),
                        const SizedBox(height: 10),
                        Text(_caption, style: sans(14, color: context.c.muted)),
                        const SizedBox(height: 14),
                        Panel(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(15),
                            child: Column(children: [
                              if (MediaQuery.sizeOf(context).width >= 1000)
                                _tableHeader(),
                              if (rows.isEmpty)
                                Container(
                                  height: 110,
                                  alignment: Alignment.center,
                                  child: Text(
                                      _tab == _Tab.none
                                          ? 'Everything on your shelves sold. Nice.'
                                          : 'No products to show yet.',
                                      style: sans(15, color: context.c.muted)),
                                )
                              else
                                for (var i = 0; i < rows.length; i++) ...[
                                  if (i > 0) const Hairline(),
                                  _row(rows[i], i, maxUnits, byId),
                                ],
                            ]),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ]);
      },
    );
  }

  Widget _hcell(String label, _SortKey? key,
      {required int flex, bool right = false}) {
    final c = context.c;
    final active = key != null && _sort == key;
    return Expanded(
      flex: flex,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: key == null ? null : () => _sortBy(key),
        child: Row(
          mainAxisAlignment:
              right ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: [
            Text(label.toUpperCase(),
                style: sans(11.5,
                    w: FontWeight.w700,
                    color: active ? c.text : c.muted,
                    ls: .8)),
            if (active)
              Icon(
                  _asc
                      ? Icons.arrow_upward_rounded
                      : Icons.arrow_downward_rounded,
                  size: 14,
                  color: c.text),
          ],
        ),
      ),
    );
  }

  Widget _tableHeader() => Container(
        color: context.c.surfaceAlt,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        child: Row(children: [
          _hcell('#', null, flex: 5),
          _hcell('Product', _SortKey.name, flex: 33),
          _hcell('In stock', null, flex: 10, right: true),
          _hcell('Units sold', _SortKey.units, flex: 11, right: true),
          _hcell('Revenue', _SortKey.revenue, flex: 15, right: true),
          _hcell('Profit', _SortKey.profit, flex: 14, right: true),
          const SizedBox(width: 20),
          _hcell('Share of units', null, flex: 14),
        ]),
      );

  Widget _row(ProductStat p, int i, int maxUnits, Map<int?, Product> byId) {
    final c = context.c;
    final prod = byId[p.productId];
    final frac = maxUnits == 0 ? 0.0 : p.units / maxUnits;
    final dead = p.units == 0;
    if (MediaQuery.sizeOf(context).width < 1000) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${i + 1}. ${p.name}', style: sans(16, w: FontWeight.w700)),
          Text(p.category, style: sans(13, color: c.muted)),
          const SizedBox(height: 8),
          Wrap(spacing: 12, runSpacing: 6, children: [
            Text('${p.units} sold', style: mono(13)),
            Text('Stock: ${prod?.stock ?? '—'}', style: mono(13)),
            Text('Revenue: ${money(p.revenue)}', style: mono(13)),
            Text('Profit: ${money(p.profit)}',
                style: mono(13, color: p.profit < 0 ? c.accent : c.success)),
          ]),
          const SizedBox(height: 8),
          LinearProgressIndicator(
              value: frac.clamp(0.0, 1.0).toDouble(),
              color: c.accent,
              backgroundColor: c.surfaceAlt),
        ]),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(20, context.u(11), 20, context.u(11)),
      child: Row(children: [
        Expanded(
            flex: 5,
            child: Text('${i + 1}',
                style: mono(13, w: FontWeight.w600, color: c.faint))),
        Expanded(
          flex: 33,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: sans(15.5, w: FontWeight.w700)),
            Text(p.category, style: sans(12.5, color: c.muted)),
          ]),
        ),
        Expanded(
          flex: 10,
          child: Text(prod == null ? '—' : '${prod.stock}',
              textAlign: TextAlign.right,
              style: mono(13.5,
                  w: FontWeight.w600,
                  color: (prod != null && prod.isLow) ? c.warn : null)),
        ),
        Expanded(
          flex: 11,
          child: Text('${p.units}',
              textAlign: TextAlign.right,
              style:
                  mono(17, w: FontWeight.w800, color: dead ? c.faint : null)),
        ),
        Expanded(
          flex: 15,
          child: Text(dead ? '—' : money(p.revenue),
              textAlign: TextAlign.right,
              style: mono(13.5, w: FontWeight.w600)),
        ),
        Expanded(
          flex: 14,
          child: Text(dead ? '—' : money(p.profit),
              textAlign: TextAlign.right,
              style: mono(13.5,
                  w: FontWeight.w600,
                  color: p.profit < 0 ? c.accent : c.success)),
        ),
        const SizedBox(width: 20),
        Expanded(
          flex: 14,
          child: dead
              ? const Align(
                  alignment: Alignment.centerLeft,
                  child: Tag('No sales', kind: TagKind.danger))
              : ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: Stack(children: [
                    Container(height: 10, color: c.surfaceAlt),
                    FractionallySizedBox(
                      widthFactor: frac.clamp(.04, 1.0).toDouble(),
                      child: Container(height: 10, color: c.accent),
                    ),
                  ]),
                ),
        ),
      ]),
    );
  }
}

enum _KpiTone { plain, success }

class _Kpi extends StatelessWidget {
  final String label;
  final String value;
  final String? sub;
  final _KpiTone tone;
  final bool warn;
  final bool big;
  const _Kpi({
    required this.label,
    required this.value,
    this.sub,
    this.tone = _KpiTone.plain,
    this.warn = false,
    this.big = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final good = tone == _KpiTone.success;
    return Panel(
      color: good ? c.successSoft : c.surface,
      borderColor: good ? c.successSoft : c.border,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Label(label),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: mono(big ? 30 : 22,
                    w: FontWeight.w800,
                    color: warn ? c.accent : (good ? c.success : null))),
          ),
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(sub!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: sans(12.5, color: c.muted)),
          ],
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final List<ProductStat> stats;
  const _CategoryCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final byCat = <String, double>{};
    for (final p in stats) {
      byCat[p.category] = (byCat[p.category] ?? 0) + p.revenue;
    }
    final entries = byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = entries.take(6).toList();
    final maxV = top.isEmpty ? 0.0 : top.first.value;

    return Panel(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('By category', style: sans(17, w: FontWeight.w700)),
        const SizedBox(height: 6),
        Expanded(
          child: top.isEmpty
              ? Center(
                  child:
                      Text('Nothing sold yet', style: sans(15, color: c.muted)))
              : Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final e in top)
                      Row(children: [
                        SizedBox(
                          width: context.u(100),
                          child: Text(e.key,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: sans(13.5, w: FontWeight.w600)),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: Stack(children: [
                              Container(height: 12, color: c.surfaceAlt),
                              FractionallySizedBox(
                                widthFactor: maxV <= 0
                                    ? .04
                                    : (e.value / maxV)
                                        .clamp(.04, 1.0)
                                        .toDouble(),
                                child: Container(height: 12, color: c.accent),
                              ),
                            ]),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: context.u(96),
                          child: Text(money(e.value),
                              textAlign: TextAlign.right,
                              style: mono(12.5, w: FontWeight.w700)),
                        ),
                      ]),
                  ],
                ),
        ),
      ]),
    );
  }
}
