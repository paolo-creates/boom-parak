import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/constants.dart';
import '../core/format.dart';
import '../data/database.dart';
import '../data/models.dart';
import '../widgets/ui.dart';

Future<Uint8List> buildReceiptPdf(Receipt r) async {
  // Embed a bundled font so item names with accents print correctly.
  pw.Font regular = pw.Font.helvetica();
  pw.Font bold = pw.Font.helveticaBold();
  try {
    regular = pw.Font.ttf(
        await rootBundle.load('assets/fonts/PlusJakartaSans-Medium.ttf'));
    bold = pw.Font.ttf(
        await rootBundle.load('assets/fonts/PlusJakartaSans-Bold.ttf'));
  } catch (_) {
    // Falls back to the built-in PDF fonts.
  }

  pw.ImageProvider? loadedLogo;
  try {
    final data = await rootBundle.load('assets/images/logo.png');
    loadedLogo = pw.MemoryImage(data.buffer.asUint8List());
  } catch (_) {}
  final pw.ImageProvider? logo = loadedLogo;

  pw.TextStyle t(double size, {bool strong = false}) =>
      pw.TextStyle(font: strong ? bold : regular, fontSize: size);
  final rule =
      pw.Divider(thickness: .6, height: 12, borderStyle: pw.BorderStyle.dashed);

  pw.Widget kv(String a, String b, {bool strong = false, double size = 10}) =>
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text(a, style: t(size, strong: strong)),
        pw.Text(b, style: t(size, strong: strong)),
      ]);

  final sale = r.sale;
  final doc = pw.Document();
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a5,
    margin: const pw.EdgeInsets.all(24),
    build: (_) => pw.Center(
      child: pw.Container(
        width: 112 * PdfPageFormat.mm,
        child: pw
            .Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          if (logo != null)
            pw.Center(child: pw.Image(logo, width: 72))
          else
            pw.Center(child: pw.Text(kShopName, style: t(16, strong: true))),
          if (kShopLine2.isNotEmpty)
            pw.Center(child: pw.Text(kShopLine2, style: t(9))),
          pw.SizedBox(height: 8),
          pw.Text('Sale ${saleCode(sale.id)}', style: t(10, strong: true)),
          pw.Text(dateTimeLabel(sale.time), style: t(10)),
          rule,
          for (final l in r.lines) ...[
            pw.Text(
                '${l.name}${l.isFreebie ? '  FREEBIE' : ''}${l.unitType == 'pack' ? '  PACK (${l.piecesPerUnit} pcs)' : '  Piece'}',
                style: t(10, strong: true)),
            pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('${l.qty} x ${receiptMoney(l.price)}', style: t(9)),
                  pw.Text(receiptMoney(l.total), style: t(10)),
                ]),
            pw.SizedBox(height: 4),
          ],
          rule,
          kv('Subtotal', receiptMoney(sale.subtotal)),
          if (sale.hasDiscount)
            kv(
                sale.discountLabel.isEmpty
                    ? 'Discount'
                    : 'Discount (${sale.discountLabel})',
                '-${receiptMoney(sale.discount)}'),
          pw.SizedBox(height: 4),
          kv('TOTAL', receiptMoney(sale.total), strong: true, size: 13),
          pw.SizedBox(height: 4),
          if (sale.method == 'cash') ...[
            kv('Cash', receiptMoney(sale.cash)),
            kv('Change', receiptMoney(sale.change)),
          ] else
            kv('Paid by', 'Card / e-wallet'),
          pw.SizedBox(height: 2),
          pw.Text(plural(sale.items, 'item'), style: t(9)),
          rule,
          pw.SizedBox(height: 4),
          pw.Center(child: pw.Text(kReceiptFooter, style: t(10))),
        ]),
      ),
    ),
  ));
  return doc.save();
}

/// Opens Android's print dialog (printers, or "Save as PDF") for one sale.
Future<void> printReceipt(BuildContext context, int saleId) async {
  try {
    final receipt = await DatabaseHelper.instance.getReceipt(saleId);
    if (receipt == null) {
      if (context.mounted) {
        toast(context, 'Sale #$saleId was not found.', error: true);
      }
      return;
    }
    final bytes = await buildReceiptPdf(receipt);
    await Printing.layoutPdf(
      name: 'Receipt-${receipt.sale.id}',
      format: PdfPageFormat.a5,
      onLayout: (_) async => bytes,
    );
  } catch (e) {
    if (context.mounted) {
      toast(context, 'Could not open the print dialog. ($e)', error: true);
    }
  }
}
