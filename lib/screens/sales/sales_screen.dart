import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/manila_time.dart';
import '../../core/shop_clock.dart';
import '../../core/theme.dart';
import '../../data/database.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../widgets/stagger.dart';
import '../../widgets/clock_warning.dart';
import '../../widgets/ui.dart';
import 'sale_detail_dialog.dart';

enum _SaleSort { newest, oldest, highest, lowest }

class SalesScreen extends StatefulWidget {
  final Future<List<SaleSummary>> Function(ReportPeriod)? loadSales;
  const SalesScreen({super.key, this.loadSales});
  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200))
    ..forward();
  final _search = TextEditingController();
  ReportPeriod _period = ReportPeriod.today;
  DateTime? _specificDate;
  _SaleSort _sort = _SaleSort.newest;
  String _q = '';

  Future<List<SaleSummary>>? _future;
  String? _key;

  @override
  void dispose() {
    _intro.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<List<SaleSummary>> _data(int version) {
    final key =
        '${_period.index}-${_specificDate?.millisecondsSinceEpoch}-$version-${manilaDayStart(ShopClock.now()).millisecondsSinceEpoch}';
    if (key != _key || _future == null) {
      _key = key;
      final selected = _specificDate;
      final r = selected == null
          ? _period.range(ShopClock.now())
          : DateRange(manilaDayStart(selected),
              manilaDayStart(selected, dayOffset: 1));
      _future = (selected == null ? widget.loadSales?.call(_period) : null) ??
          DatabaseHelper.instance.getSales(start: r.start, end: r.end);
    }
    return _future!;
  }

  List<SaleSummary> _apply(List<SaleSummary> all) {
    final q = _q.trim().toLowerCase();
    final list = all
        .where((s) =>
            q.isEmpty ||
            saleCode(s.id).toLowerCase().contains(q) ||
            '${s.id}' == q)
        .toList();
    switch (_sort) {
      case _SaleSort.newest:
        list.sort((a, b) => b.time.compareTo(a.time));
        break;
      case _SaleSort.oldest:
        list.sort((a, b) => a.time.compareTo(b.time));
        break;
      case _SaleSort.highest:
        list.sort((a, b) => b.total.compareTo(a.total));
        break;
      case _SaleSort.lowest:
        list.sort((a, b) => a.total.compareTo(b.total));
        break;
    }
    return list;
  }

  Widget _tile(BuildContext context, String label, String value,
      {Color? color}) {
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Label(label),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: mono(22, w: FontWeight.w800, color: color)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final version = context.select<AppState, int>((s) => s.dataVersion);

    return LayoutBuilder(builder: (context, box) {
      final compact = box.maxWidth < 900 || box.maxHeight < 550;
      final inset = compact ? 16.0 : 28.0;
      return FutureBuilder<List<SaleSummary>>(
        future: _data(version),
        builder: (context, snap) {
          final all = snap.connectionState == ConnectionState.waiting
              ? null
              : snap.data;
          final list = all == null ? <SaleSummary>[] : _apply(all);
          final total = list.fold<double>(0, (a, s) => a + s.total);
          final discounts = list.fold<double>(0, (a, s) => a + s.discount);
          final header = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stagger(
                anim: _intro,
                start: 0,
                child: const PageHeader(
                    title: 'Sales History',
                    subtitle:
                        'Transactions shared across your signed-in devices'),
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
              const SizedBox(height: 16),
              Stagger(
                anim: _intro,
                start: .1,
                child: AdaptiveStats(children: [
                  _tile(context, 'Sales', '${list.length}'),
                  _tile(context, 'Taken', money(total), color: c.success),
                  _tile(context, 'Discounts given', money(discounts)),
                ]),
              ),
              const SizedBox(height: 16),
              Stagger(
                anim: _intro,
                start: .14,
                child: AdaptiveFilters(
                  search: SearchField(
                    controller: _search,
                    onChanged: (v) => setState(() => _q = v),
                    hint: 'Find ticket, e.g. TX-1001',
                  ),
                  filters: Wrap(spacing: 8, runSpacing: 8, children: [
                    Pill(
                        label: 'Newest',
                        selected: _sort == _SaleSort.newest,
                        onTap: () => setState(() => _sort = _SaleSort.newest)),
                    Pill(
                        label: 'Oldest',
                        selected: _sort == _SaleSort.oldest,
                        onTap: () => setState(() => _sort = _SaleSort.oldest)),
                    Pill(
                        label: 'Biggest sale',
                        selected: _sort == _SaleSort.highest,
                        onTap: () => setState(() => _sort = _SaleSort.highest)),
                    Pill(
                        label: 'Smallest sale',
                        selected: _sort == _SaleSort.lowest,
                        onTap: () => setState(() => _sort = _SaleSort.lowest)),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
            ],
          );
          Widget? status;
          if (snap.hasError) {
            status = EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'Could not load sales',
              message: 'Check your connection. ${snap.error}',
              buttonLabel: 'Try again',
              onPressed: () => setState(() => _key = null),
            );
          } else if (all == null) {
            status = Center(child: CircularProgressIndicator(color: c.accent));
          } else if (list.isEmpty) {
            status = const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No sales here',
              message:
                  'Nothing was rung up in this period. Try a longer range.',
            );
          }

          // The filters and results share one scroll position, including when
          // the keyboard leaves only a small viewport in landscape.
          return CustomScrollView(slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, compact ? 16 : 24, inset, 0),
              sliver: SliverToBoxAdapter(child: header),
            ),
            if (status != null)
              SliverToBoxAdapter(
                  child: Padding(
                padding: EdgeInsets.all(inset),
                child: status,
              ))
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 0, inset, 24),
                sliver: SliverList.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _SaleRow(sale: list[i]),
                ),
              ),
          ]);
        },
      );
    });
  }
}

class _SaleRow extends StatelessWidget {
  final SaleSummary sale;
  const _SaleRow({required this.sale});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (MediaQuery.sizeOf(context).width < 600) {
      return TapCard(
        onTap: () => showSaleDetail(context, sale.id),
        color: c.surfaceAlt,
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(saleCode(sale.id),
                    style: mono(16, w: FontWeight.w800))),
            Flexible(
                child: Text(money(sale.total),
                    style: mono(17, w: FontWeight.w800, color: c.success))),
          ]),
          const SizedBox(height: 6),
          Text(dateTimeLabel(sale.time), style: sans(13, color: c.muted)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 6, children: [
            Text('${plural(sale.items, 'item')} sold',
                style: sans(13, color: c.muted)),
            Text(
                sale.method == 'cash'
                    ? 'Cash: ${money(sale.cash)}'
                    : 'Card / e-wallet',
                style: sans(13, color: c.muted)),
            if (sale.hasDiscount)
              Tag('Discount -${money(sale.discount)}', kind: TagKind.success),
          ]),
        ]),
      );
    }
    return TapCard(
      onTap: () => showSaleDetail(context, sale.id),
      color: c.surfaceAlt,
      radius: 14,
      padding: EdgeInsets.fromLTRB(18, context.u(14), 18, context.u(14)),
      child: Row(children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(saleCode(sale.id), style: mono(16, w: FontWeight.w800)),
              const SizedBox(width: 10),
              Flexible(
                child: Text(dateTimeLabel(sale.time),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sans(13, color: c.muted)),
              ),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              Text('${plural(sale.items, 'item')} sold',
                  style: sans(13.5, color: c.muted)),
              if (sale.hasDiscount) ...[
                const SizedBox(width: 10),
                Tag('Discount -${money(sale.discount)}', kind: TagKind.success),
              ],
            ]),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(money(sale.total),
              style: mono(18, w: FontWeight.w800, color: c.success)),
          const SizedBox(height: 3),
          Text(
              sale.method == 'cash'
                  ? 'Cash: ${money(sale.cash)}'
                  : 'Card / e-wallet',
              style: mono(11.5, w: FontWeight.w500, color: c.muted)),
        ]),
      ]),
    );
  }
}
