import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';
import 'checkout_dialog.dart';

class CartPanel extends StatelessWidget {
  const CartPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = context.watch<AppState>();
    final lines = s.cart.values.toList();

    Widget summary(String label, Widget value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(
                child: label.isEmpty
                    ? const SizedBox()
                    : Text(label, style: sans(14, color: c.muted))),
            value,
          ]),
        );

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(left: BorderSide(color: c.border)),
      ),
      child: Column(children: [
        Container(
          padding: EdgeInsets.fromLTRB(22, context.u(16), 18, context.u(16)),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.border))),
          child: Row(children: [
            Container(
              width: context.u(42),
              height: context.u(42),
              decoration: BoxDecoration(
                  color: c.accentSoft, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.shopping_bag_outlined,
                  size: context.u(22), color: c.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Current sale', style: sans(17, w: FontWeight.w700)),
                    Text(
                        '${s.cartCount} ${s.cartCount == 1 ? 'item' : 'items'} in ticket',
                        style: sans(12.5, color: c.muted)),
                  ]),
            ),
            if (lines.isNotEmpty)
              TextButton.icon(
                onPressed: s.clearCart,
                style: TextButton.styleFrom(foregroundColor: c.muted),
                icon: Icon(Icons.delete_outline_rounded, size: context.u(18)),
                label: Text('Clear', style: sans(13.5, w: FontWeight.w600)),
              ),
          ]),
        ),
        Expanded(
          child: lines.isEmpty
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: context.u(84),
                      height: context.u(84),
                      decoration: BoxDecoration(
                          color: c.surfaceAlt,
                          shape: BoxShape.circle,
                          border: Border.all(color: c.border)),
                    ),
                    const SizedBox(height: 16),
                    Text('No items yet', style: sans(16, w: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text('Tap a product to add it',
                        style: sans(13, color: c.muted)),
                  ]),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  itemCount: lines.length,
                  separatorBuilder: (_, __) => const Hairline(),
                  itemBuilder: (_, i) => _CartRow(line: lines[i]),
                ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(22, context.u(14), 22, context.u(20)),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            summary('Subtotal',
                Text(money(s.cartTotal), style: mono(14, w: FontWeight.w600))),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Discount ', style: sans(14, color: c.muted)),
                    GestureDetector(
                      onTap: lines.isEmpty
                          ? null
                          : () => showCheckout(context, focusDiscount: true),
                      child: Text('(Edit)',
                          style: sans(13.5, w: FontWeight.w600, color: c.accent)
                              .copyWith(decoration: TextDecoration.underline)),
                    ),
                    Text('at checkout', style: sans(12.5, color: c.faint)),
                  ]),
            ),
            const SizedBox(height: 8),
            const Hairline(),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('Total', style: sans(18, w: FontWeight.w800)),
              const Spacer(),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(money(s.cartTotal),
                      style: mono(30, w: FontWeight.w800)),
                ),
              ),
            ]),
            SizedBox(height: context.u(16)),
            PrimaryButton(
              label: 'Charge ${money(s.cartTotal)}',
              icon: Icons.payments_outlined,
              height: 56,
              fontSize: 17,
              expand: true,
              onPressed: lines.isEmpty ? null : () => showCheckout(context),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _CartRow extends StatelessWidget {
  final CartLine line;
  const _CartRow({required this.line});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = context.read<AppState>();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Text(line.product.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: sans(15, w: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
          Text(money(line.total), style: mono(14, w: FontWeight.w700)),
        ]),
        if (line.isFreebie)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: const Tag('FREEBIE', kind: TagKind.accent),
            ),
          ),
        if (line.unitType == 'pack')
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child:
                  Tag('PACK (${line.piecesPerUnit} pcs)', kind: TagKind.accent),
            ),
          ),
        const SizedBox(height: 8),
        Row(children: [
          Text(
              '${money(line.unitPrice)} / ${line.unitType == 'pack' ? 'pack' : 'piece'}',
              style: mono(12, w: FontWeight.w500, color: c.muted)),
          const Spacer(),
          IconBtn(
              icon: Icons.remove_rounded,
              size: 36,
              onTap: () => s.decrement(line)),
          SizedBox(
            width: context.u(42),
            child: Center(
                child:
                    Text('${line.qty}', style: mono(16, w: FontWeight.w800))),
          ),
          IconBtn(
              icon: Icons.add_rounded,
              size: 36,
              onTap: () {
                final err = s.increment(line);
                if (err != null) toast(context, err, error: true);
              }),
        ]),
      ]),
    );
  }
}
