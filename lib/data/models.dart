import '../core/manila_time.dart';
import 'payment_method.dart';

class Product {
  final int? id;
  final String name;
  final String category;
  final double cost;
  final double price;
  final int stock;
  final int reorderLevel;
  final bool hasPack;
  final int packSize;
  final double packPrice;

  const Product({
    this.id,
    required this.name,
    required this.category,
    required this.cost,
    required this.price,
    required this.stock,
    required this.reorderLevel,
    this.hasPack = false,
    this.packSize = 1,
    this.packPrice = 0,
  });

  bool get isOut => stock <= 0;
  bool get isLow => stock <= reorderLevel;
  double get marginPct => price <= 0 ? 0 : (price - cost) / price * 100;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'category': category,
        'cost_price': cost,
        'selling_price': price,
        'stock_quantity': stock,
        'reorder_level': reorderLevel,
        'archived': 0,
        'has_pack': hasPack ? 1 : 0,
        'pack_size': packSize,
        'pack_price': packPrice,
      };

  factory Product.fromMap(Map<String, Object?> m) => Product(
        id: m['id'] as int,
        name: m['name'] as String,
        category: m['category'] as String,
        cost: (m['cost_price'] as num).toDouble(),
        price: (m['selling_price'] as num).toDouble(),
        stock: (m['stock_quantity'] as num).toInt(),
        reorderLevel: (m['reorder_level'] as num).toInt(),
        hasPack: (m['has_pack'] as num?)?.toInt() == 1,
        packSize: (m['pack_size'] as num?)?.toInt() ?? 1,
        packPrice: (m['pack_price'] as num?)?.toDouble() ?? 0,
      );
}

class CartLine {
  Product product;
  int qty;
  final String unitType;
  final bool isFreebie;
  CartLine(this.product, this.qty,
      {this.unitType = 'piece', this.isFreebie = false});
  int get piecesPerUnit => unitType == 'pack' ? product.packSize : 1;
  int get totalPiecesDeducted => qty * piecesPerUnit;
  double get unitPrice =>
      isFreebie ? 0 : (unitType == 'pack' ? product.packPrice : product.price);
  double get total => unitPrice * qty;
}

enum DiscountType { none, amount }

class CheckoutInput {
  final DiscountType discountType;
  final double discountValue;
  final String paymentMethod;
  PaymentMethod get normalizedMethod => PaymentMethod.normalize(paymentMethod);
  final double cashReceived;
  const CheckoutInput({
    required this.discountType,
    required this.discountValue,
    required this.paymentMethod,
    required this.cashReceived,
  });
}

class CheckoutResult {
  final int? saleId;
  final double total;
  final double discount;
  final double change;
  final String? error;
  final PaymentMethod paymentMethod;

  const CheckoutResult(
      {required this.saleId,
      required this.total,
      required this.discount,
      required this.change,
      this.paymentMethod = PaymentMethod.unknown})
      : error = null;

  const CheckoutResult.error(String message)
      : saleId = null,
        paymentMethod = PaymentMethod.unknown,
        total = 0,
        discount = 0,
        change = 0,
        error = message;

  bool get ok => saleId != null;
}

class SaleSummary {
  final int id;
  final double subtotal;
  final double discount;
  final String discountLabel;
  final double total;
  final double cash;
  final double change;
  final String method;
  final DateTime time;
  final int items;

  const SaleSummary({
    required this.id,
    required this.subtotal,
    required this.discount,
    required this.discountLabel,
    required this.total,
    required this.cash,
    required this.change,
    required this.method,
    required this.time,
    required this.items,
  });

  bool get hasDiscount => discount > 0.004;

  factory SaleSummary.fromMap(Map<String, Object?> m) => SaleSummary(
        id: m['id'] as int,
        subtotal: (m['subtotal'] as num).toDouble(),
        discount: (m['discount_amount'] as num).toDouble(),
        discountLabel: m['discount_label'] as String,
        total: (m['total_amount'] as num).toDouble(),
        cash: (m['cash_received'] as num).toDouble(),
        change: (m['change_given'] as num).toDouble(),
        method: m['payment_method'] as String,
        time: parseSaleTimestamp(m['timestamp'] as String),
        items: (m['items'] as num).toInt(),
      );
}

class ReceiptLine {
  final int? id;
  final int? productId;
  final String name;
  final int qty;
  final double price;
  final String unitType;
  final int piecesPerUnit;
  final int totalPiecesDeducted;
  final bool isFreebie;
  const ReceiptLine(this.name, this.qty, this.price,
      {this.id,
      this.productId,
      this.unitType = 'piece',
      this.piecesPerUnit = 1,
      this.isFreebie = false,
      this.totalPiecesDeducted = 0});
  double get total => price * qty;
}

/// A line in a corrected sale. Existing lines retain their original pricing.
class SaleEditLine {
  final int? saleItemId;
  final int? productId;
  final String unitType;
  final int quantity;

  const SaleEditLine({
    this.saleItemId,
    required this.productId,
    required this.unitType,
    required this.quantity,
  });

  Map<String, Object?> toMap() => {
        'sale_item_id': saleItemId,
        'product_id': productId,
        'unit_type': unitType,
        'quantity': quantity,
      };
}

class Receipt {
  final SaleSummary sale;
  final List<ReceiptLine> lines;
  const Receipt(this.sale, this.lines);
}

class ProductStat {
  final int? productId;
  final String name;
  final String category;
  final int units;
  final double revenue; // net of ticket discounts
  final double cost;
  const ProductStat({
    required this.productId,
    required this.name,
    required this.category,
    required this.units,
    required this.revenue,
    required this.cost,
  });
  double get profit => revenue - cost;
}

class ReportData {
  final List<SaleSummary> sales;
  final List<ProductStat> stats;
  const ReportData(this.sales, this.stats);

  double get revenue => sales.fold(0.0, (a, s) => a + s.total);
  double get gross => sales.fold(0.0, (a, s) => a + s.subtotal);
  double get discounts => sales.fold(0.0, (a, s) => a + s.discount);
  int get units => sales.fold(0, (a, s) => a + s.items);
  double get cost => stats.fold(0.0, (a, p) => a + p.cost);
  double get profit => revenue - cost;
  double get avgSale => sales.isEmpty ? 0 : revenue / sales.length;
}

class DateRange {
  final DateTime? start;
  final DateTime? end;
  const DateRange(this.start, this.end);
}

enum ReportPeriod { today, week, month30, thisMonth, all }

extension ReportPeriodX on ReportPeriod {
  String get label {
    switch (this) {
      case ReportPeriod.today:
        return 'Today';
      case ReportPeriod.week:
        return 'Last 7 days';
      case ReportPeriod.month30:
        return 'Last 30 days';
      case ReportPeriod.thisMonth:
        return 'This month';
      case ReportPeriod.all:
        return 'All time';
    }
  }

  DateRange range(DateTime now) {
    final tomorrow = manilaDayStart(now, dayOffset: 1);
    switch (this) {
      case ReportPeriod.today:
        return DateRange(manilaDayStart(now), tomorrow);
      case ReportPeriod.week:
        return DateRange(manilaDayStart(now, dayOffset: -6), tomorrow);
      case ReportPeriod.month30:
        return DateRange(manilaDayStart(now, dayOffset: -29), tomorrow);
      case ReportPeriod.thisMonth:
        return DateRange(manilaMonthStart(now), tomorrow);
      case ReportPeriod.all:
        return const DateRange(null, null);
    }
  }
}

class TrendBucket {
  final String label;
  final double value;
  const TrendBucket(this.label, this.value);
}
