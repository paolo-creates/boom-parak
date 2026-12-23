import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/format.dart';
import '../core/manila_time.dart';
import '../core/shop_clock.dart';
import '../data/database.dart';
import '../data/models.dart';
import '../data/payment_method.dart';
import '../printing/printer_service.dart';
import '../printing/receipt_snapshot_repository.dart';

class AppState extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  RealtimeChannel? _realtime;
  bool _initialized = false;
  Timer? _dayTimer;

  void _scheduleManilaDayRefresh() {
    _dayTimer?.cancel();
    final now = ShopClock.now();
    final nextDay = manilaDayStart(now, dayOffset: 1);
    _dayTimer = Timer(nextDay.difference(now), () async {
      try {
        await refresh();
      } catch (e) {
        debugPrint('Could not refresh daily totals: $e');
      }
      if (_initialized) _scheduleManilaDayRefresh();
    });
  }

  bool loading = true;
  bool clockSyncFailed = false;
  String? loadError;
  String? userRole;
  int tab = 0; // 0 Register, 1 Stockroom, 2 Sales, 3 Reports
  int dataVersion = 0; // bumps whenever stored data changes
  bool dark; // dark mode, remembered between launches

  AppState({this.dark = false});

  Future<void> _syncClock() async {
    clockSyncFailed = !await ShopClock.sync();
  }

  Future<void> syncClockAndRefresh() async {
    if (!_initialized) return;
    await _syncClock();
    try {
      await refresh();
    } catch (e) {
      debugPrint('Could not refresh shop data: $e');
      notifyListeners();
    }
    if (_initialized) _scheduleManilaDayRefresh();
  }

  List<Product> products = [];
  double todayTotal = 0;
  int todayCount = 0;

  String category = 'All';
  String query = '';
  String sellingUnit = 'piece';
  final Map<String, CartLine> cart = {};
  bool _cartRestored = false;
  Future<void> _cartWrites = Future<void>.value();
  String _cartKey(int productId, String unit, [bool freebie = false]) =>
      '$productId:$unit${freebie ? ':free' : ''}';

  String? get _cartStorageKey {
    final user = Supabase.instance.client.auth.currentUser;
    return user == null ? null : 'open_ticket_${user.id}';
  }

  Future<void> _restoreCart() async {
    final key = _cartStorageKey;
    if (key == null || _cartRestored) return;
    try {
      final saved = await _db.getSetting(key);
      if (saved != null) {
        final entries = jsonDecode(saved) as List<dynamic>;
        final byId = {for (final product in products) product.id: product};
        final restored = <String, CartLine>{};
        for (final entry in entries) {
          if (entry is! Map) continue;
          final snapshot = entry['product'];
          final product = byId[entry['product_id']] ??
              (snapshot is Map
                  ? Product.fromMap(Map<String, Object?>.from(snapshot))
                  : null);
          final unit = entry['unit_type'];
          final qty = entry['quantity'];
          if (product == null ||
              product.id == null ||
              qty is! int ||
              qty < 1 ||
              (unit != 'piece' && unit != 'pack') ||
              (unit == 'pack' && (!product.hasPack || product.packSize < 1))) {
            continue;
          }
          final freebie = entry['is_freebie'] == true;
          final line = CartLine(product, qty,
              unitType: unit as String, isFreebie: freebie);
          restored[_cartKey(product.id!, unit, freebie)] = line;
        }
        cart
          ..clear()
          ..addAll(restored);
      }
    } catch (e) {
      debugPrint('Could not restore the open ticket: $e');
    }
    _cartRestored = true;
  }

  Future<void> _saveCart() {
    if (!_cartRestored) return Future<void>.value();
    final key = _cartStorageKey;
    if (key == null) return Future<void>.value();
    final value = jsonEncode([
      for (final line in cart.values)
        {
          'product_id': line.product.id,
          'unit_type': line.unitType,
          'quantity': line.qty,
          'is_freebie': line.isFreebie,
          'product': line.product.toMap(),
        }
    ]);
    _cartWrites =
        _cartWrites.then((_) => _db.setSetting(key, value)).catchError(
              (Object e) => debugPrint('Could not save the open ticket: $e'),
            );
    return _cartWrites;
  }

  Future<void> toggleDark() async {
    dark = !dark;
    notifyListeners();
    await _db.setSetting('dark', dark ? '1' : '0');
  }

  void goTo(int i) {
    tab = i;
    notifyListeners();
  }

  Future<void> init() async {
    if (_initialized) {
      loading = true;
      loadError = null;
      notifyListeners();
      try {
        await _loadRole();
        await _syncClock();
        await refresh();
        await _restoreCart();
        _scheduleManilaDayRefresh();
        loadError = null;
      } catch (e) {
        loadError = e.toString();
      }
      loading = false;
      notifyListeners();
      return;
    }
    _initialized = true;
    _realtime = Supabase.instance.client
        .channel('pos-shared-data')
        .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'products',
            callback: (_) => refresh())
        .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'sales',
            callback: (_) => refresh())
        .subscribe();
    try {
      await _loadRole();
      await _syncClock();
      await refresh();
      await _restoreCart();
      _scheduleManilaDayRefresh();
      loadError = null;
    } catch (e) {
      loadError = e.toString();
    }
    loading = false;
    notifyListeners();
  }

  Future<void> signedOut() async {
    _dayTimer?.cancel();
    await _cartWrites;
    cart.clear();
    _cartRestored = false;
    final channel = _realtime;
    _realtime = null;
    _initialized = false;
    userRole = null;
    loading = true;
    loadError = null;
    if (channel != null) await Supabase.instance.client.removeChannel(channel);
  }

  Future<void> _loadRole() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) throw StateError('Sign in to continue.');
    final profile = await Supabase.instance.client
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();
    final role = profile?['role'] as String?;
    if (role != 'admin' && role != 'staff') {
      throw StateError(
          'This account has no shop role yet. Ask the admin to set it up.');
    }
    userRole = role;
  }

  bool get isAdmin => userRole == 'admin';

  Future<void> createStaffAccount(
      {required String email, required String password}) async {
    final response = await Supabase.instance.client.functions.invoke(
      'create-staff',
      body: {'email': email.trim(), 'password': password},
    );
    if (response.status < 200 || response.status >= 300) {
      final data = response.data;
      throw StateError(data is Map
          ? (data['error'] ?? 'Could not create staff account').toString()
          : 'Could not create staff account.');
    }
  }

  @override
  void dispose() {
    _dayTimer?.cancel();
    final channel = _realtime;
    if (channel != null) Supabase.instance.client.removeChannel(channel);
    super.dispose();
  }

  Future<void> refresh() async {
    products = await _db.getProducts();

    final r = ReportPeriod.today.range(ShopClock.now());
    final today = await _db.getSales(start: r.start, end: r.end);
    todayTotal = today.fold(0.0, (a, s) => a + s.total);
    todayCount = today.length;

    // Refresh product details without silently removing an open ticket's lines.
    final byId = {for (final pr in products) pr.id!: pr};
    for (final line in cart.values) {
      final fresh = byId[line.product.id];
      if (fresh != null) line.product = fresh;
    }
    if (category != 'All' && !products.any((x) => x.category == category)) {
      category = 'All';
    }
    dataVersion++;
    await _saveCart();
    notifyListeners();
  }

  // ── Register filters ─────────────────────────────────────────────────────

  List<String> get categories {
    final available =
        sellingUnit == 'pack' ? products.where((x) => x.hasPack) : products;
    final s = available.map((x) => x.category).toSet().toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return ['All', ...s];
  }

  List<Product> get filtered {
    final q = query.trim().toLowerCase();
    return products.where((x) {
      final okUnit = sellingUnit == 'piece' || x.hasPack;
      final okCat = category == 'All' || x.category == category;
      final okQ = q.isEmpty ||
          x.name.toLowerCase().contains(q) ||
          x.category.toLowerCase().contains(q);
      return okUnit && okCat && okQ;
    }).toList()
      ..sort((a, b) {
        final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return byName != 0 ? byName : (a.id ?? 0).compareTo(b.id ?? 0);
      });
  }

  void setSellingUnit(String unit) {
    sellingUnit = unit;
    if (unit == 'pack' &&
        category != 'All' &&
        !products.any((p) => p.hasPack && p.category == category)) {
      category = 'All';
    }
    notifyListeners();
  }

  void setCategory(String c) {
    category = c;
    notifyListeners();
  }

  void setQuery(String q) {
    query = q;
    notifyListeners();
  }

  // ── Ticket ───────────────────────────────────────────────────────────────

  double get cartTotal => round2(cart.values.fold(0.0, (a, l) => a + l.total));
  int get cartCount => cart.values.fold(0, (a, l) => a + l.qty);
  int qtyInCart(Product pr) => cart.values
      .where((l) => l.product.id == pr.id)
      .fold(0, (a, l) => a + l.qty);
  String unitFor(Product pr) => sellingUnit;
  int committedPieces(Product pr) => cart.values
      .where((l) => l.product.id == pr.id)
      .fold(0, (a, l) => a + l.totalPiecesDeducted);

  /// Returns an error message, or null on success.
  String? addToCart(Product pr, {String? unitType, bool isFreebie = false}) {
    final unit = unitType ?? unitFor(pr);
    if (unit == 'pack' && !pr.hasPack) {
      return 'Pack selling is not enabled for ${pr.name}.';
    }
    if (unit == 'pack' && pr.packSize <= 0) {
      return 'Set a valid pack size for ${pr.name}.';
    }
    final key = _cartKey(pr.id!, unit, isFreebie);
    final line = cart[key];
    final next = (line?.qty ?? 0) + 1;
    final requested = unit == 'pack' ? pr.packSize : 1;
    final remaining = pr.stock - committedPieces(pr);
    if (requested > remaining) {
      return 'Only $remaining pieces of ${pr.name} remain available.';
    }
    if (line == null) {
      cart[key] = CartLine(pr, 1, unitType: unit, isFreebie: isFreebie);
    } else {
      line.qty = next;
    }
    notifyListeners();
    _saveCart();
    return null;
  }

  String? increment(CartLine l) =>
      addToCart(l.product, unitType: l.unitType, isFreebie: l.isFreebie);

  void decrement(CartLine l) {
    if (l.qty <= 1) {
      cart.remove(_cartKey(l.product.id!, l.unitType, l.isFreebie));
    } else {
      l.qty--;
    }
    notifyListeners();
    _saveCart();
  }

  void clearCart() {
    cart.clear();
    notifyListeners();
    _saveCart();
  }

  Future<CheckoutResult> checkout(CheckoutInput input) async {
    if (cart.isEmpty) return const CheckoutResult.error('The ticket is empty.');
    final lines = [
      for (final l in cart.values)
        ReceiptLine(l.product.name, l.qty, l.unitPrice,
            unitType: l.unitType,
            piecesPerUnit: l.piecesPerUnit,
            isFreebie: l.isFreebie),
    ];
    try {
      final res = await _db.checkout(cart.values.toList(), input);
      cart.clear();
      await _saveCart();
      // The server has committed the sale. Never report checkout failure if
      // local receipt storage, printing, or the subsequent refresh fails.
      if (res.ok) {
        final receipt = Receipt(
            SaleSummary(
              id: res.saleId!,
              subtotal: round2(res.total + res.discount),
              discount: res.discount,
              discountLabel: '',
              total: res.total,
              cash: input.cashReceived,
              change: res.change,
              method: input.normalizedMethod.name,
              time: ShopClock.now(),
              items: lines.fold(0, (n, l) => n + l.qty),
            ),
            lines);
        unawaited(onPaymentConfirmed(receipt, input.normalizedMethod));
      }
      try {
        await refresh();
      } catch (e) {
        debugPrint('Sale saved; refresh failed: $e');
      }
      return res;
    } on CheckoutException catch (e) {
      await refresh();
      return CheckoutResult.error(e.message);
    } catch (e) {
      return CheckoutResult.error('Checkout failed. Nothing was saved. ($e)');
    }
  }

  /// Persist the confirmed receipt before submitting any printer work.
  Future<void> onPaymentConfirmed(
      Receipt snapshot, PaymentMethod paymentMethod) async {
    final printer = PrinterService.instance;
    try {
      // Prices can change on another terminal during checkout.
      final lineTotal = snapshot.lines.fold(0.0, (n, l) => n + l.total);
      final Receipt receipt;
      if ((lineTotal - snapshot.sale.subtotal).abs() > .005) {
        receipt = await _db.getReceipt(snapshot.sale.id) ??
            (throw StateError('Confirmed receipt is unavailable.'));
      } else {
        receipt = snapshot;
      }
      await const ReceiptSnapshotRepository().save(receipt);
      if (printer.settings.autoPrint) await printer.printReceipt(receipt);
    } catch (e) {
      printer.reportFailure(
          snapshot.sale.id, 'Sale saved. Receipt could not be prepared: $e');
    }
    if (DrawerPolicy.shouldOpen(paymentMethod,
        enabled: printer.settings.openDrawerOnCash)) {
      await printer.openDrawer(saleId: snapshot.sale.id);
    }
  }

  // ── Inventory ────────────────────────────────────────────────────────────

  Future<void> saveProduct(Product pr) async {
    await _db.saveProduct(pr);
    await refresh();
  }

  Future<void> restock(Product pr, int amount) async {
    await _db.addStock(pr.id!, amount);
    await refresh();
  }

  Future<String> removeProduct(Product pr) async {
    final deleted = await _db.removeProduct(pr.id!);
    cart.removeWhere((_, line) => line.product.id == pr.id);
    await refresh();
    return deleted
        ? '${pr.name} deleted.'
        : '${pr.name} removed from the shelves. Past sales keep their history.';
  }
}
