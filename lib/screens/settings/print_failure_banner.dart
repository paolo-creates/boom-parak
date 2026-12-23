import 'package:flutter/material.dart';

import '../../printing/printer_service.dart';
import '../../services/receipt_service.dart';
import 'printer_settings_screen.dart';

class PrintFailureBanner extends StatelessWidget {
  const PrintFailureBanner({super.key});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: PrinterService.instance,
        builder: (context, _) {
          final printer = PrinterService.instance;
          final id = printer.failedSaleId;
          if (id == null) return const SizedBox.shrink();
          return Material(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(children: [
                const Icon(Icons.print_disabled_outlined),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                        'Sale saved. Receipt printing failed. ${printer.error ?? ''}')),
                TextButton(
                    onPressed:
                        printer.busy ? null : () => printReceipt(context, id),
                    child: const Text('Retry Print')),
                IconButton(
                    tooltip: 'Printer Settings',
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const PrinterSettingsScreen())),
                    icon: const Icon(Icons.settings_outlined)),
                IconButton(
                    tooltip: 'Dismiss',
                    onPressed: printer.dismissFailure,
                    icon: const Icon(Icons.close)),
              ]),
            ),
          );
        },
      );
}
