import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/ui.dart';

class ProductCard extends StatelessWidget {
  final Product product;
  final int inCart;
  final VoidCallback onTap;
  final String unitType;
  const ProductCard(
      {super.key,
      required this.product,
      required this.inCart,
      required this.onTap,
      required this.unitType});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final out = product.isOut;
    final low = product.isLow && !out;
    final picked = inCart > 0;
    return Opacity(
      opacity: out ? .5 : 1,
      child: TapCard(
        onTap: out ? null : onTap,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        borderColor: picked ? c.accent : (low ? c.warnBorder : c.border),
        borderWidth: (picked || low) ? 1.6 : 1,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(product.category.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sans(11, w: FontWeight.w600, color: c.muted, ls: .8)),
            ),
            if (low) const Tag('Low Stock', kind: TagKind.warn),
            if (out) const Tag('Sold out', kind: TagKind.danger),
            if (picked) ...[
              const SizedBox(width: 6),
              Container(
                constraints: BoxConstraints(minWidth: context.u(26)),
                height: context.u(26),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: c.accent, borderRadius: BorderRadius.circular(13)),
                child: Text('×$inCart',
                    style: mono(12, w: FontWeight.w800, color: c.onAccent)),
              ),
            ],
          ]),
          const SizedBox(height: 6),
          Text(product.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: sans(16, w: FontWeight.w700, h: 1.25)),
          const Spacer(),
          const Hairline(),
          const SizedBox(height: 8),
          Text(
              unitType == 'pack' ? 'PACK PRICE • ${product.packSize} PCS' : 'PIECE PRICE',
              style: sans(11, w: FontWeight.w700, color: c.faint, ls: .3)),
          const SizedBox(height: 2),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(money(unitType == 'pack' ? product.packPrice : product.price),
                    style: mono(19, w: FontWeight.w800)),
              ),
            ),
            const SizedBox(width: 6),
            Text('${product.stock} pcs',
                style: mono(12,
                    w: low ? FontWeight.w700 : FontWeight.w500,
                    color: low ? c.warn : c.muted)),
          ]),
        ]),
      ),
    );
  }
}
