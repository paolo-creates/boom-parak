import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/manila_time.dart';
import 'models.dart';

class CheckoutException implements Exception {
  final String message;
  CheckoutException(this.message);
  @override
  String toString() => message;
}

/// Local SQLite is retained for device-only preferences. Shared POS records
/// live in Supabase so every signed-in terminal uses the same inventory.
class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._();
  DatabaseHelper._();

  Database? _db;
  SupabaseClient get _client => Supabase.instance.client;
  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'twol_fireworks.db');
    return openDatabase(path, version: 3, onCreate: (db, _) async {
      await db.execute(
          'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
    }, onUpgrade: (db, oldVersion, _) async {
      if (oldVersion < 2) {
        await db.execute(
            'CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
      }
    });
  }

  Future<String?> getSetting(String key) async {
    final rows = await (await database)
        .query('settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    await (await database).insert('settings', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Product>> getProducts() async {
    final rows =
        await _client.from('products').select().eq('archived', 0).order('name');
    return rows
        .map((row) => Product.fromMap(Map<String, Object?>.from(row)))
        .toList();
  }

  Future<void> saveProduct(Product product) async {
    final values = product.toMap();
    if (product.id == null) {
      await _client.from('products').insert(values);
    } else {
      // Product edits must not overwrite a stock deduction made by another
      // terminal while this edit form was open. Stock changes use restock or checkout.
      values.remove('stock_quantity');
      await _client.from('products').update(values).eq('id', product.id!);
    }
  }

  Future<void> addStock(int id, int amount) async {
    await _client.rpc('adjust_product_stock', params: {
      'p_product_id': id,
      'p_amount': amount,
    });
  }

  Future<bool> removeProduct(int id) async {
    final used = await _client
        .from('sale_items')
        .select('id')
        .eq('product_id', id)
        .limit(1);
    if (used.isEmpty) {
      final deleted =
          await _client.from('products').delete().eq('id', id).select('id');
      if (deleted.isNotEmpty) return true;
    }

    // Products referenced by sales must stay in place for report history.
    // Also archive when a hard delete was filtered by database permissions.
    final archived = await _client
        .from('products')
        .update({'archived': 1})
        .eq('id', id)
        .select('id');
    if (archived.isNotEmpty) return false;
    throw StateError(
        'The product could not be deleted. Check your account permissions and try again.');
  }

  Future<CheckoutResult> checkout(
      List<CartLine> lines, CheckoutInput input) async {
    try {
      final hasFreebies = lines.any((line) => line.isFreebie);
      final result = await _client.rpc(
          hasFreebies ? 'checkout_sale_with_freebies' : 'checkout_sale',
          params: {
            'p_lines': lines
                .map((line) => {
                      'product_id': line.product.id,
                      'quantity': line.qty,
                      'unit_type': line.unitType,
                      if (hasFreebies) 'is_freebie': line.isFreebie,
                    })
                .toList(),
            'p_discount_amount': input.discountType == DiscountType.amount
                ? input.discountValue
                : 0,
            'p_payment_method': input.normalizedMethod.databaseValue,
            'p_cash_received': input.cashReceived,
          });
      final row = Map<String, dynamic>.from(result as Map);
      return CheckoutResult(
        paymentMethod: input.normalizedMethod,
        saleId: (row['sale_id'] as num).toInt(),
        total: (row['total'] as num).toDouble(),
        discount: (row['discount'] as num).toDouble(),
        change: (row['change'] as num).toDouble(),
      );
    } on PostgrestException catch (e) {
      throw CheckoutException(e.message);
    }
  }

  // Read every page, including when the server's row limit is below 1000.
  Future<List<Map<String, dynamic>>> _pages(
      Future<List<Map<String, dynamic>>> Function(int, int) fetch) async {
    final rows = <Map<String, dynamic>>[];
    while (true) {
      final page = await fetch(rows.length, rows.length + 999);
      if (page.isEmpty) return rows;
      rows.addAll(page);
    }
  }

  Future<List<SaleSummary>> getSales({DateTime? start, DateTime? end}) async {
    final rows = await _pages((from, to) async {
      var query = _client.from('sales').select('*, sale_items(quantity)');
      // Allow for timestamp columns with or without a time zone. Apply the
      // exact interval after parsing, using the same timestamps as All time.
      if (start != null) {
        query = query.gte('timestamp',
            start.toUtc().subtract(const Duration(days: 1)).toIso8601String());
      }
      if (end != null) {
        query = query.lt('timestamp',
            end.toUtc().add(const Duration(days: 1)).toIso8601String());
      }
      return await query.order('id', ascending: false).range(from, to);
    });
    return rows
        .map((row) {
          final map = Map<String, Object?>.from(row);
          final items = (row['sale_items'] as List?) ?? const [];
          map['items'] = items.fold<int>(
              0, (sum, item) => sum + ((item['quantity'] as num).toInt()));
          return SaleSummary.fromMap(map);
        })
        .where((sale) => inSaleRange(sale.time, start: start, end: end))
        .toList();
  }

  Future<List<ProductStat>> productStats(
      {DateTime? start, DateTime? end}) async {
    final rows = await _pages((from, to) async {
      var query = _client
          .from('sale_items')
          .select('*, sales!inner(subtotal,total_amount,timestamp)');
      if (start != null) {
        query = query.gte('sales.timestamp',
            start.toUtc().subtract(const Duration(days: 1)).toIso8601String());
      }
      if (end != null) {
        query = query.lt('sales.timestamp',
            end.toUtc().add(const Duration(days: 1)).toIso8601String());
      }
      return await query.order('id').range(from, to);
    });
    final groups = <int?, _StatAccumulator>{};
    for (final row in rows) {
      final sale = row['sales'] as Map<String, dynamic>;
      final time = parseSaleTimestamp(sale['timestamp'] as String);
      if (!inSaleRange(time, start: start, end: end)) continue;
      final subtotal = (sale['subtotal'] as num).toDouble();
      final total = (sale['total_amount'] as num).toDouble();
      final quantity = (row['quantity'] as num).toInt();
      final pieces = (row['pieces_per_unit'] as num).toInt();
      final key = (row['product_id'] as num?)?.toInt();
      final group = groups.putIfAbsent(
          key,
          () => _StatAccumulator(
              row['product_name'] as String, row['category'] as String));
      group.units += quantity;
      group.revenue += (row['price'] as num).toDouble() *
          quantity *
          (subtotal > 0 ? total / subtotal : 1);
      group.cost += (row['cost'] as num).toDouble() * quantity * pieces;
    }
    return groups.entries
        .map((entry) => ProductStat(
              productId: entry.key,
              name: entry.value.name,
              category: entry.value.category,
              units: entry.value.units,
              revenue: entry.value.revenue,
              cost: entry.value.cost,
            ))
        .toList();
  }

  Future<ReportData> report({DateTime? start, DateTime? end}) async =>
      ReportData(await getSales(start: start, end: end),
          await productStats(start: start, end: end));

  Future<Receipt?> getReceipt(int saleId) async {
    final sales = await _client
        .from('sales')
        .select('*, sale_items(*)')
        .eq('id', saleId)
        .limit(1);
    if (sales.isEmpty) return null;
    final row = sales.first;
    final items = (row['sale_items'] as List?) ?? const [];
    final saleMap = Map<String, Object?>.from(row)
      ..['items'] = items.fold<int>(
          0, (sum, item) => sum + ((item['quantity'] as num).toInt()));
    return Receipt(
      SaleSummary.fromMap(saleMap),
      items
          .map((item) => ReceiptLine(
                item['product_name'] as String,
                (item['quantity'] as num).toInt(),
                (item['unit_price'] as num).toDouble(),
                id: (item['id'] as num).toInt(),
                productId: (item['product_id'] as num?)?.toInt(),
                unitType: item['unit_type'] as String,
                isFreebie: item['is_freebie'] == true,
                piecesPerUnit: (item['pieces_per_unit'] as num).toInt(),
                totalPiecesDeducted:
                    (item['total_pieces_deducted'] as num).toInt(),
              ))
          .toList(),
    );
  }

  /// Remove a sale. Restoring stock is optional because a deleted ticket may
  /// represent goods that were actually handed to the customer.
  Future<void> deleteSale(Receipt receipt, {required bool restoreStock}) async {
    await _client.rpc('delete_sale_and_restore_stock', params: {
      'p_sale_id': receipt.sale.id,
      'p_restore_stock': restoreStock,
    });
  }

  Future<void> updateSale(Receipt receipt, List<SaleEditLine> lines,
      {required bool syncStock, required double cashReceived}) async {
    await _client.rpc('edit_sale', params: {
      'p_sale_id': receipt.sale.id,
      'p_lines': lines.map((line) => line.toMap()).toList(),
      'p_original_lines': receipt.lines
          .map((line) => {
                'id': line.id,
                'quantity': line.qty,
              })
          .toList(),
      'p_sync_stock': syncStock,
      'p_cash_received': cashReceived,
    });
  }
}

class _StatAccumulator {
  final String name;
  final String category;
  int units = 0;
  double revenue = 0;
  double cost = 0;
  _StatAccumulator(this.name, this.category);
}
