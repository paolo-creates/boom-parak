import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/database.dart';
import '../../data/models.dart';
import '../../services/receipt_service.dart';
import '../../printing/receipt_snapshot_repository.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';
import 'sale_edit_dialog.dart';

Future<void> showSaleDetail(BuildContext context, int saleId) =>
    showAppDialog<void>(
      context,
      maxWidth: 520,
      builder: (ctx) => ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 720),
        child: FutureBuilder<Receipt?>(
          future: DatabaseHelper.instance.getReceipt(saleId),
          builder: (_, snap) {
            final r = snap.data;
            if (r == null) {
              return SizedBox(
                  height: 180,
                  child: Center(
                      child: CircularProgressIndicator(color: ctx.c.accent)));
            }
            return _Body(receipt: r);
          },
        ),
      ),
    );

class _Body extends StatelessWidget {
  final Receipt receipt;
  const _Body({required this.receipt});

  Widget _kv(BuildContext context, String a, String b, {Color? color}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Text(a, style: sans(14.5, color: context.c.muted)),
          const Spacer(),
          Text(b, style: mono(14.5, w: FontWeight.w700, color: color)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final sale = receipt.sale;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(saleCode(sale.id), style: mono(24, w: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(dateTimeLabel(sale.time), style: sans(14, color: c.muted)),
          const SizedBox(height: 14),
          const Hairline(),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                for (final l in receipt.lines)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Expanded(
                        child: Text(
                            '${l.qty} × ${l.name}${l.isFreebie ? '  •  FREEBIE' : ''}${l.unitType == 'pack' ? '  •  PACK (${l.piecesPerUnit} pcs)' : '  •  Piece'}',
                            maxLines: 2,
                            style: sans(15, w: FontWeight.w600)),
                      ),
                      const SizedBox(width: 10),
                      Text(money(l.total),
                          style: mono(14.5, w: FontWeight.w600)),
                    ]),
                  ),
              ],
            ),
          ),
          const Hairline(),
          const SizedBox(height: 8),
          _kv(context, 'Subtotal', money(sale.subtotal)),
          if (sale.hasDiscount)
            _kv(
                context,
                sale.discountLabel.isEmpty
                    ? 'Discount'
                    : 'Discount (${sale.discountLabel})',
                '-${money(sale.discount)}',
                color: c.success),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Text('Total', style: sans(17, w: FontWeight.w800)),
              const Spacer(),
              Text(money(sale.total), style: mono(24, w: FontWeight.w800)),
            ]),
          ),
          if (sale.method == 'cash') ...[
            _kv(context, 'Cash received', money(sale.cash)),
            _kv(context, 'Change given', money(sale.change)),
          ] else
            _kv(context, 'Paid by', 'Card or e-wallet'),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                SecondaryButton(
                    label: 'Edit sale',
                    height: 50,
                    onPressed: () => _editSale(context, receipt)),
                const SizedBox(width: 8),
                SecondaryButton(
                    label: 'Delete',
                    height: 50,
                    onPressed: () => _deleteSale(context, receipt)),
                const SizedBox(width: 8),
                SecondaryButton(
                    label: 'Close',
                    height: 50,
                    onPressed: () => Navigator.pop(context)),
                const SizedBox(width: 12),
                PrimaryButton(
                  label: 'Reprint receipt',
                  icon: Icons.print_outlined,
                  height: 50,
                  onPressed: () => printReceipt(context, sale.id),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _editSale(BuildContext context, Receipt receipt) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => SaleEditDialog(receipt: receipt),
  );
  if (saved == true && context.mounted) {
    await context.read<AppState>().refresh();
    if (context.mounted) Navigator.pop(context);
  }
}

Future<void> _deleteSale(BuildContext context, Receipt receipt) async {
  var restoreStock = true;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
              title: Text('Delete ${saleCode(receipt.sale.id)}?'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text(
                    'This removes the transaction from sales history and reports.'),
                CheckboxListTile(
                    value: restoreStock,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Return sold items to stock'),
                    subtitle: const Text(
                        'Turn this off if the customer kept the items.'),
                    onChanged: (v) =>
                        setLocal(() => restoreStock = v ?? false)),
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel')),
                FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Colors.red),
                    onPressed: () async {
                      try {
                        await DatabaseHelper.instance
                            .deleteSale(receipt, restoreStock: restoreStock);
                        try {
                          await const ReceiptSnapshotRepository()
                              .remove(receipt.sale.id);
                        } catch (_) {}
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                              content: Text('Could not delete sale: $e')));
                        }
                      }
                    },
                    child: const Text('Delete sale'))
              ],
            )),
  );
  if (confirmed == true && context.mounted) {
    await context.read<AppState>().refresh();
    if (context.mounted) Navigator.pop(context);
  }
}
