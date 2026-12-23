import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/stagger.dart';
import '../../widgets/ui.dart';
import 'product_form.dart';

enum _Sort { name, low, price, newest }

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200))
    ..forward();
  final _search = TextEditingController();
  String _q = '';
  _Sort _sort = _Sort.name;
  bool _lowOnly = false;

  @override
  void dispose() {
    _intro.dispose();
    _search.dispose();
    super.dispose();
  }

  List<Product> _visible(List<Product> all) {
    final t = _q.trim().toLowerCase();
    final list = all.where((p) {
      if (_lowOnly && !p.isLow) return false;
      return t.isEmpty ||
          p.name.toLowerCase().contains(t) ||
          p.category.toLowerCase().contains(t);
    }).toList();
    switch (_sort) {
      case _Sort.name:
        break; // already A to Z from the database
      case _Sort.low:
        list.sort((a, b) => a.stock.compareTo(b.stock));
        break;
      case _Sort.price:
        list.sort((a, b) => b.price.compareTo(a.price));
        break;
      case _Sort.newest:
        list.sort((a, b) => (b.id ?? 0).compareTo(a.id ?? 0));
        break;
    }
    return list;
  }

  Widget _stat(BuildContext context, String label, String value,
      {bool warn = false}) {
    final c = context.c;
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Label(label),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value,
              style:
                  mono(22, w: FontWeight.w800, color: warn ? c.accent : null)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final all = s.products;
    final list = _visible(all);
    final units = all.fold<int>(0, (a, p) => a + p.stock);
    final atCost = all.fold<double>(0, (a, p) => a + p.cost * p.stock);
    final low = all.where((p) => p.isLow).length;

    return LayoutBuilder(builder: (context, box) {
      final narrow = box.maxWidth < 900;
      final inset = narrow || box.maxHeight < 550 ? 16.0 : 28.0;
      final header =
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stagger(
          anim: _intro,
          start: 0,
          child: PageHeader(
            title: 'Stockroom Inventory',
            subtitle:
                'Manage fireworks quantities, prices, and low-stock limits',
            trailing: PrimaryButton(
              label: 'Add Product',
              icon: Icons.add_rounded,
              onPressed: () => showProductForm(context),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Stagger(
          anim: _intro,
          start: .08,
          child: AdaptiveStats(children: [
            _stat(context, 'Product lines', '${all.length}'),
            _stat(context, 'Units on the shelf', '$units'),
            _stat(context, 'Stock value at cost', money(atCost)),
            _stat(context, 'Low or sold out', '$low', warn: low > 0),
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
              hint: 'Search name or category...',
            ),
            filters: Wrap(spacing: 8, runSpacing: 8, children: [
              Pill(
                  label: 'A to Z',
                  selected: _sort == _Sort.name,
                  onTap: () => setState(() => _sort = _Sort.name)),
              Pill(
                  label: 'Lowest stock',
                  selected: _sort == _Sort.low,
                  onTap: () => setState(() => _sort = _Sort.low)),
              Pill(
                  label: 'Highest price',
                  selected: _sort == _Sort.price,
                  onTap: () => setState(() => _sort = _Sort.price)),
              Pill(
                  label: 'Newest',
                  selected: _sort == _Sort.newest,
                  onTap: () => setState(() => _sort = _Sort.newest)),
              Pill(
                  label: 'Low stock only',
                  icon: Icons.warning_amber_rounded,
                  selected: _lowOnly,
                  onTap: () => setState(() => _lowOnly = !_lowOnly)),
            ]),
          ),
        ),
        const SizedBox(height: 16),
      ]);
      return CustomScrollView(slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, inset, inset, 0),
          sliver: SliverToBoxAdapter(child: header),
        ),
        if (all.isEmpty)
          SliverToBoxAdapter(
              child: Padding(
            padding: EdgeInsets.all(inset),
            child: EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'No products yet',
              message: 'Add products with their cost, selling price and stock.',
              buttonLabel: 'Add your first product',
              onPressed: () => showProductForm(context),
            ),
          ))
        else ...[
          if (!narrow)
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: inset),
              sliver: SliverToBoxAdapter(child: _header(context)),
            ),
          if (list.isEmpty)
            SliverToBoxAdapter(
                child: Padding(
              padding: EdgeInsets.all(inset),
              child: Text('Nothing matches.',
                  style: sans(15, color: context.c.muted)),
            ))
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, 0, inset, 24),
              sliver: SliverList.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) => const Hairline(),
                itemBuilder: (_, i) => ColoredBox(
                  color: context.c.surface,
                  child: _ProductRow(product: list[i], compact: narrow),
                ),
              ),
            ),
        ],
      ]);
    });
  }

  Widget _header(BuildContext context) => Container(
        color: context.c.surfaceAlt,
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
        child: Row(children: [
          const Expanded(flex: 30, child: Label('Product name')),
          const Expanded(flex: 14, child: Label('Category')),
          const Expanded(
              flex: 12, child: Label('Cost price', align: TextAlign.right)),
          const Expanded(
              flex: 12, child: Label('Selling price', align: TextAlign.right)),
          const Expanded(
              flex: 8, child: Label('Margin', align: TextAlign.right)),
          const Expanded(
              flex: 14, child: Label('Stock level', align: TextAlign.center)),
          SizedBox(width: 230),
        ]),
      );
}

class _ProductRow extends StatelessWidget {
  final Product product;
  final bool compact;
  const _ProductRow({required this.product, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final p = product;
    if (compact) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.name, style: sans(16, w: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(p.category, style: sans(13, color: c.muted)),
          const SizedBox(height: 10),
          Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Cost ${money(p.cost)}', style: mono(13)),
                Text('Price ${money(p.price)}',
                    style: mono(13, w: FontWeight.w700)),
                Text('Margin ${p.marginPct.toStringAsFixed(0)}%',
                    style: mono(13)),
                Tag(p.isOut ? 'Sold out' : '${p.stock} units',
                    kind: p.isOut
                        ? TagKind.danger
                        : p.isLow
                            ? TagKind.warn
                            : TagKind.neutral),
              ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            SoftButton(label: 'Restock', onTap: () => showRestock(context, p)),
            IconBtn(
                icon: Icons.edit_outlined,
                tooltip: 'Edit',
                onTap: () => showProductForm(context, product: p)),
            IconBtn(
                icon: Icons.delete_outline_rounded,
                tooltip: 'Delete',
                fg: c.accent,
                onTap: () => _delete(context)),
          ]),
        ]),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(20, context.u(10), 12, context.u(10)),
      child: Row(children: [
        Expanded(
          flex: 30,
          child: Text(p.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: sans(15.5, w: FontWeight.w700)),
        ),
        Expanded(
          flex: 14,
          child: Text(p.category,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: sans(14, color: c.muted)),
        ),
        Expanded(
            flex: 12,
            child: Text(money(p.cost),
                textAlign: TextAlign.right,
                style: mono(13.5, w: FontWeight.w500, color: c.muted))),
        Expanded(
            flex: 12,
            child: Text(money(p.price),
                textAlign: TextAlign.right,
                style: mono(13.5, w: FontWeight.w800))),
        Expanded(
            flex: 8,
            child: Text('${p.marginPct.toStringAsFixed(0)}%',
                textAlign: TextAlign.right,
                style: mono(13,
                    w: FontWeight.w500,
                    color: p.marginPct < 0 ? c.accent : c.muted))),
        Expanded(
          flex: 14,
          child: Center(
            child: p.isOut
                ? const Tag('Sold out', kind: TagKind.danger)
                : Tag('${p.stock} units',
                    kind: p.isLow ? TagKind.warn : TagKind.neutral,
                    isMono: true),
          ),
        ),
        SizedBox(
          width: 230,
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            SoftButton(label: 'Restock', onTap: () => showRestock(context, p)),
            const SizedBox(width: 8),
            IconBtn(
                icon: Icons.edit_outlined,
                tooltip: 'Edit',
                size: 36,
                onTap: () => showProductForm(context, product: p)),
            const SizedBox(width: 8),
            IconBtn(
              icon: Icons.delete_outline_rounded,
              tooltip: 'Delete',
              size: 36,
              fg: c.accent,
              onTap: () => _delete(context),
            ),
          ]),
        ),
      ]),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final p = product;
    final s = context.read<AppState>();
    final ok = await confirmDialog(
      context,
      title: 'Delete ${p.name}?',
      message:
          'It leaves the shelves. If it has sales, its history stays in your reports.',
      confirmLabel: 'Delete',
    );
    if (!ok) return;
    try {
      final msg = await s.removeProduct(p);
      if (context.mounted) toast(context, msg);
    } catch (e) {
      if (context.mounted) toast(context, 'Could not remove ${p.name}: $e');
    }
  }
}
