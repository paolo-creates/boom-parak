import 'dart:convert';
import 'dart:typed_data';

import '../core/format.dart';
import '../data/models.dart';
import 'printer_settings.dart';

/// Uses the printer's default ASCII code page. Unsupported glyphs become '?'.
class EscPosReceiptBuilder {
  final PrinterSettings settings;
  const EscPosReceiptBuilder(this.settings);
  int get width => settings.paper.columns;

  String _ascii(String s) =>
      String.fromCharCodes(s.runes.map((r) => r >= 32 && r <= 126 ? r : 63));
  List<String> _wrap(String text) {
    var s = _ascii(text);
    final lines = <String>[];
    while (s.length > width) {
      var cut = s.lastIndexOf(' ', width);
      if (cut <= 0) cut = width;
      lines.add(s.substring(0, cut));
      s = s.substring(cut).trimLeft();
    }
    lines.add(s);
    return lines;
  }

  Uint8List build(Receipt receipt) {
    final bytes = BytesBuilder();
    void cmd(List<int> v) => bytes.add(v);
    void line(String s) {
      for (final part in _wrap(s)) {
        bytes.add(ascii.encode('$part\n'));
      }
    }

    void pair(String a, String b) {
      a = _ascii(a);
      b = _ascii(b);
      if (a.length + b.length + 1 > width) {
        line(a);
        line(b.padLeft(width));
      } else {
        line(a.padRight(width - b.length) + b);
      }
    }

    void centered(String s) {
      for (final part in _wrap(s)) {
        line(part);
      }
    }

    cmd([0x1b, 0x40]); // initialize
    cmd([0x1b, 0x61, 1, 0x1b, 0x45, 1]);
    centered(settings.storeName);
    cmd([0x1b, 0x45, 0]);
    if (settings.header.isNotEmpty) centered(settings.header);
    cmd([0x1b, 0x61, 0]);
    final sale = receipt.sale;
    line('Sale ${saleCode(sale.id)}');
    line(dateTimeLabel(sale.time));
    line('-' * width);
    for (final l in receipt.lines) {
      line('${l.name}${l.isFreebie ? ' (FREE)' : ''}');
      final unit = l.unitType == 'pack' ? 'pack/${l.piecesPerUnit}pcs' : 'pc';
      line('${l.qty} $unit x ${receiptMoney(l.price)}');
      pair('', receiptMoney(l.total));
    }
    line('-' * width);
    pair('Subtotal', receiptMoney(sale.subtotal));
    if (sale.hasDiscount) pair('Discount', '-${receiptMoney(sale.discount)}');
    cmd([0x1b, 0x45, 1]);
    pair('TOTAL', receiptMoney(sale.total));
    cmd([0x1b, 0x45, 0]);
    if (sale.method == 'cash') {
      pair('Cash', receiptMoney(sale.cash));
      pair('Change', receiptMoney(sale.change));
    } else {
      line('Paid by: Card / e-wallet');
    }
    line('-' * width);
    if (settings.footer.isNotEmpty) {
      cmd([0x1b, 0x61, 1]);
      centered(settings.footer);
      cmd([0x1b, 0x61, 0]);
    }
    _finish(cmd);
    return bytes.takeBytes();
  }

  void _finish(void Function(List<int>) cmd) {
    cmd(List.filled(settings.feedLines.clamp(0, 10), 0x0a));
    if (settings.autoCut) cmd([0x1d, 0x56, 0]);
  }

  Uint8List testPrint() {
    final b = BytesBuilder();
    b.add([0x1b, 0x40]);
    b.add(ascii.encode('Printer test - ${settings.paper.label}\n'));
    b.add(ascii.encode('1234567890' * (width ~/ 10) +
        '1234567890'.substring(0, width % 10) +
        '\n'));
    b.add(ascii.encode('|' + '-' * (width - 2) + '|\n'));
    b.add(ascii.encode('Sample item\n2 pc x PHP 10.00\n'));
    b.add(ascii.encode('TOTAL'.padRight(width - 9) + 'PHP 20.00\n'));
    _finish(b.add);
    return b.takeBytes();
  }
}
