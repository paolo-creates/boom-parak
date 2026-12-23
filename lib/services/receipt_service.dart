import 'package:flutter/widgets.dart';

import '../data/database.dart';
import '../printing/printer_service.dart';
import '../printing/receipt_snapshot_repository.dart';
import '../widgets/ui.dart';

/// Direct reprint. The local snapshot also permits retries without a network.
Future<void> printReceipt(BuildContext context, int saleId) async {
  final printer = PrinterService.instance;
  try {
    final receipt = await const ReceiptSnapshotRepository().load(saleId) ??
        await DatabaseHelper.instance.getReceipt(saleId);
    if (receipt == null) throw StateError('Receipt was not found.');
    if (await printer.printReceipt(receipt, reconnect: true)) {
      if (context.mounted) toast(context, 'Receipt sent to printer.');
    }
  } catch (e) {
    printer.reportFailure(saleId, 'Could not load receipt: $e');
    if (context.mounted) toast(context, 'Could not load receipt.', error: true);
  }
}
