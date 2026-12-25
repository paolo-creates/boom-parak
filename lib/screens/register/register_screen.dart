import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/manila_time.dart';
import '../../core/shop_clock.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../widgets/stagger.dart';
import '../../widgets/ui.dart';
import 'cart_panel.dart';
import 'product_card.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1300))
    ..forward();
  final _search = TextEditingController();

  @override
  void dispose() {
    _intro.dispose();
    _search.dispose();
    super.dispose();
  }

  bool _isLandscapeTablet(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.shortestSide >= 600 && size.width > size.height;
  }

  SliverGridDelegate _productGridDelegate(BuildContext context, double width) {
    if (_isLandscapeTablet(context)) {
      return SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        mainAxisExtent: context.u(172).clamp(172.0, 242.0).toDouble(),
      );
    }
    final size = MediaQuery.sizeOf(context);
    if (size.width < 600 && size.height >= size.width) {
      return const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 172,
      );
    }
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: (width / 250).floor().clamp(1, 8),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      mainAxisExtent: 172,
    );
  }

  Widget _grid(AppState s, List<Product> items) {
    if (s.products.isEmpty) {
      return EmptyState(
        icon: Icons.inventory_2_outlined,
        title: 'Your shelves are empty',
        message:
            'Add your first products in the Stockroom and they will appear here, ready to sell.',
        buttonLabel: 'Add products',
        onPressed: () => s.goTo(1),
      );
    }
    if (items.isEmpty) {
      return EmptyState(
        icon: s.sellingUnit == 'pack'
            ? Icons.inventory_2_outlined
            : Icons.search_off_rounded,
        title: s.sellingUnit == 'pack' ? 'No pack products' : 'No matches',
        message: s.sellingUnit == 'pack'
            ? 'No products with pack selling are available for this search or category.'
            : 'Try a different search or pick another category.',
      );
    }
    return LayoutBuilder(builder: (context, box) {
      return GridView.builder(
        padding: const EdgeInsets.only(bottom: 28),
        gridDelegate: _productGridDelegate(context, box.maxWidth),
        itemCount: items.length,
        itemBuilder: (_, i) {
          return _card(s, items[i], i);
        },
      );
    });
  }

  Widget _card(AppState s, Product pr, int i) {
    final card = ProductCard(
      product: pr,
      inCart: s.qtyInCart(pr),
      unitType: s.unitFor(pr),
      onTap: () {
        final err = s.addToCart(pr);
        if (err != null) toast(context, err, error: true);
      },
    );
    if (i >= 12) return card;
    return Stagger(
        anim: _intro,
        start: .14 + i * .04,
        slide: const Offset(0, .05),
        child: card);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = context.watch<AppState>();
    final items = s.filtered;
    final cats = s.categories;
    final availableWidth = MediaQuery.sizeOf(context).width;
    final size = MediaQuery.sizeOf(context);
    final phone =
        availableWidth < 1000 || size.height > size.width || size.height < 500;
    final cartW = (availableWidth * .3).clamp(360.0, 470.0).toDouble();

    final header = Stagger(
      anim: _intro,
      start: 0,
      child: PageHeader(
        bar: true,
        title: 'Register',
        badge: const Tag(kRegisterTag, kind: TagKind.accent),
        subtitle:
            '${dateLabel(manilaTime(ShopClock.now()))}  •  $kTerminalName',
        trailing: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 18, 10),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.border),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: context.u(40),
              height: context.u(40),
              decoration: BoxDecoration(
                  color: c.successSoft,
                  borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.trending_up_rounded,
                  size: context.u(22), color: c.success),
            ),
            const SizedBox(width: 12),
            Flexible(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                  Text("TODAY'S SALES",
                      style:
                          sans(11, w: FontWeight.w700, color: c.muted, ls: .8)),
                  const SizedBox(height: 2),
                  Text.rich(TextSpan(children: [
                    TextSpan(
                        text: money(s.todayTotal),
                        style: mono(20, w: FontWeight.w800, color: c.success)),
                    TextSpan(
                        text: '  (${plural(s.todayCount, 'sale')})',
                        style: mono(12, w: FontWeight.w500, color: c.muted)),
                  ])),
                ])),
          ]),
        ),
      ),
    );
    final controls = <Widget>[
      Stagger(
        anim: _intro,
        start: .06,
        child: SearchField(
            controller: _search,
            onChanged: s.setQuery,
            hint: 'Search products by name...'),
      ),
      const SizedBox(height: 14),
      Stagger(
        anim: _intro,
        start: .08,
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('SELLING UNIT',
                style: sans(11, w: FontWeight.w700, color: c.muted, ls: .7)),
            const SizedBox(width: 10),
            Pill(
              label: 'Piece',
              selected: s.sellingUnit == 'piece',
              onTap: () => s.setSellingUnit('piece'),
            ),
            const SizedBox(width: 8),
            Pill(
              label: 'Pack / Bulk',
              selected: s.sellingUnit == 'pack',
              onTap: () => s.setSellingUnit('pack'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Stagger(
        anim: _intro,
        start: .1,
        child: SizedBox(
          height: context.u(46),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: cats.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) => Pill(
              label: cats[i],
              selected: cats[i] == s.category,
              onTap: () => s.setCategory(cats[i]),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
    ];
    final browser = phone
        ? CustomScrollView(slivers: [
            SliverToBoxAdapter(child: header),
            SliverToBoxAdapter(
                child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(children: controls),
            )),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              sliver: items.isEmpty || s.products.isEmpty
                  ? SliverToBoxAdapter(child: _grid(s, items))
                  : SliverLayoutBuilder(builder: (context, box) {
                      return SliverGrid(
                        gridDelegate:
                            _productGridDelegate(context, box.crossAxisExtent),
                        delegate: SliverChildBuilderDelegate(
                          (_, i) => _card(s, items[i], i),
                          childCount: items.length,
                        ),
                      );
                    }),
            ),
          ])
        : Column(children: [
            header,
            Expanded(
                child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Column(
                  children: [...controls, Expanded(child: _grid(s, items))]),
            )),
          ]);
    final cart = Stagger(
      anim: _intro,
      start: .18,
      slide: const Offset(.05, 0),
      child: Container(
        decoration: BoxDecoration(
            color: c.surface, border: Border.all(color: c.border)),
        child: const CartPanel(),
      ),
    );

    if (phone) {
      return Column(children: [
        Expanded(child: browser),
        Material(
          color: c.surface,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  label: 'View sale (${s.cartCount}) · ${money(s.cartTotal)}',
                  icon: Icons.shopping_bag_outlined,
                  expand: true,
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: c.surface,
                    builder: (_) => SizedBox(
                      height: MediaQuery.sizeOf(context).height * .86,
                      child: cart,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]);
    }
    return Row(children: [
      Expanded(child: browser),
      SizedBox(width: cartW, child: cart),
    ]);
  }
}
