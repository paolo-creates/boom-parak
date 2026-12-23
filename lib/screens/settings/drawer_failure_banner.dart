import 'package:flutter/material.dart';

import '../../printing/printer_service.dart';

class DrawerFailureBanner extends StatelessWidget {
  const DrawerFailureBanner({super.key});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: PrinterService.instance,
        builder: (context, _) {
          final printer = PrinterService.instance;
          final id = printer.failedDrawerSaleId;
          if (id == null) return const SizedBox.shrink();
          return Material(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(children: [
                const Icon(Icons.point_of_sale),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                        'Sale saved. Drawer command failed. ${printer.drawerError ?? ''}')),
                TextButton(
                  onPressed: printer.busy
                      ? null
                      : () => printer.openDrawer(saleId: id, reconnect: true),
                  child: const Text('Retry Drawer'),
                ),
                IconButton(
                  tooltip: 'Dismiss',
                  onPressed: printer.dismissDrawerFailure,
                  icon: const Icon(Icons.close),
                ),
              ]),
            ),
          );
        },
      );
}
