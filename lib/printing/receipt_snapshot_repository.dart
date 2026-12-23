import 'dart:convert';

import '../data/database.dart';
import '../data/models.dart';

/// A local copy of confirmed receipts remains available if the network drops.
class ReceiptSnapshotRepository {
  const ReceiptSnapshotRepository();
  Future<void> save(Receipt r) => DatabaseHelper.instance.setSetting(
      'receipt_snapshot_v1_${r.sale.id}',
      jsonEncode({
        'id': r.sale.id,
        'subtotal': r.sale.subtotal,
        'discount': r.sale.discount,
        'discountLabel': r.sale.discountLabel,
        'total': r.sale.total,
        'cash': r.sale.cash,
        'change': r.sale.change,
        'method': r.sale.method,
        'time': r.sale.time.toIso8601String(),
        'items': r.sale.items,
        'lines': [
          for (final l in r.lines)
            {
              'name': l.name,
              'qty': l.qty,
              'price': l.price,
              'unit': l.unitType,
              'pieces': l.piecesPerUnit,
              'free': l.isFreebie,
            }
        ],
      }));

  Future<Receipt?> load(int id) async {
    final raw =
        await DatabaseHelper.instance.getSetting('receipt_snapshot_v1_$id');
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw) as Map;
      double n(String key) => (m[key] as num).toDouble();
      return Receipt(
          SaleSummary(
              id: m['id'] as int,
              subtotal: n('subtotal'),
              discount: n('discount'),
              discountLabel: m['discountLabel'] as String,
              total: n('total'),
              cash: n('cash'),
              change: n('change'),
              method: m['method'] as String,
              time: DateTime.parse(m['time'] as String),
              items: m['items'] as int),
          [
            for (final l in m['lines'] as List)
              ReceiptLine(l['name'] as String, l['qty'] as int,
                  (l['price'] as num).toDouble(),
                  unitType: l['unit'] as String,
                  piecesPerUnit: l['pieces'] as int,
                  isFreebie: l['free'] as bool),
          ]);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> remove(int id) async {
    await (await DatabaseHelper.instance.database).delete('settings',
        where: 'key = ?', whereArgs: ['receipt_snapshot_v1_$id']);
  }
}
