import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/payment_method.dart';
import '../../printing/printer_service.dart';
import '../../services/receipt_service.dart';
import '../settings/print_failure_banner.dart';
import '../settings/drawer_failure_banner.dart';
import '../../widgets/ui.dart';

Future<void> showSaleComplete(BuildContext context, CheckoutResult r) {
  return showAppDialog<void>(
    context,
    maxWidth: 480,
    builder: (ctx) {
      final c = ctx.c;
      return Padding(
        padding: const EdgeInsets.fromLTRB(30, 32, 30, 26),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutBack,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              width: 76,
              height: 76,
              decoration:
                  BoxDecoration(color: c.successSoft, shape: BoxShape.circle),
              child: Icon(Icons.check_rounded, size: 44, color: c.success),
            ),
          ),
          const SizedBox(height: 16),
          Text('Sale complete', style: sans(24, w: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('${saleCode(r.saleId!)}  •  ${money(r.total)}',
              style: mono(14, w: FontWeight.w500, color: c.muted)),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.border),
            ),
            child: Column(children: [
              Text(r.change > 0.004 ? 'Change to give' : 'Paid in full',
                  style: sans(14.5, w: FontWeight.w600, color: c.muted)),
              if (r.change > 0.004)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(money(r.change),
                      style: mono(46, w: FontWeight.w800, color: c.success)),
                ),
              if (r.discount > 0.004)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Discount given: ${money(r.discount)}',
                      style: sans(13.5, w: FontWeight.w600, color: c.muted)),
                ),
            ]),
          ),
          const SizedBox(height: 22),
          const PrintFailureBanner(),
          const DrawerFailureBanner(),
          if (r.paymentMethod == PaymentMethod.cash)
            AnimatedBuilder(
              animation: PrinterService.instance,
              builder: (context, _) {
                final printer = PrinterService.instance;
                if (printer.settings.openDrawerOnCash) {
                  return const SizedBox.shrink();
                }
                return TextButton.icon(
                  onPressed: printer.busy
                      ? null
                      : () async {
                          final ok = await printer.openDrawer(
                              saleId: r.saleId, reconnect: true);
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Drawer command failed.')),
                            );
                          }
                        },
                  icon: const Icon(Icons.point_of_sale),
                  label: const Text('Open Drawer'),
                );
              },
            ),
          Row(children: [
            Expanded(
              child: SecondaryButton(
                label: 'Print receipt',
                icon: Icons.print_outlined,
                expand: true,
                onPressed: () => printReceipt(ctx, r.saleId!),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: PrimaryButton(
                label: 'New sale',
                icon: Icons.add_rounded,
                expand: true,
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ]),
        ]),
      );
    },
  );
}
