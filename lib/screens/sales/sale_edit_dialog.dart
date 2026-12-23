import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../printing/receipt_snapshot_repository.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/database.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

class _EditRow {
  final ReceiptLine? original;
  final Product? product;
  final String unit;
  int quantity;

  _EditRow.existing(ReceiptLine line)
      : original = line,
        product = null,
        unit = line.unitType,
        quantity = line.qty;

  _EditRow.added(Product this.product, this.unit)
      : original = null,
        quantity = 1;

  int? get productId => original?.productId ?? product?.id;
  String get name => original?.name ?? product!.name;
  double get price =>
      original?.price ?? (unit == 'pack' ? product!.packPrice : product!.price);
  int get pieces =>
      original?.piecesPerUnit ?? (unit == 'pack' ? product!.packSize : 1);
  bool get isFreebie => original?.isFreebie ?? false;
}

class SaleEditDialog extends StatefulWidget {
  final Receipt receipt;
  const SaleEditDialog({super.key, required this.receipt});

  @override
  State<SaleEditDialog> createState() => _SaleEditDialogState();
}

class _SaleEditDialogState extends State<SaleEditDialog> {
  late final List<_EditRow> _rows =
      widget.receipt.lines.map(_EditRow.existing).toList();
  late final TextEditingController _cash =
      TextEditingController(text: widget.receipt.sale.cash.toStringAsFixed(2));
  final _search = TextEditingController();
  final _saleScroll = ScrollController();
  String _query = '';
  bool _syncStock = true;
  bool _saving = false;
  bool _showProducts = false;
  bool _showSettings = false;
  String? _error;

  double get _subtotal =>
      round2(_rows.fold<double>(0, (s, r) => s + r.price * r.quantity));
  double get _discount =>
      widget.receipt.sale.discount.clamp(0, _subtotal).toDouble();
  double get _total => round2(_subtotal - _discount);
  int get _units => _rows.fold(0, (s, r) => s + r.quantity);

  @override
  void dispose() {
    _cash.dispose();
    _search.dispose();
    _saleScroll.dispose();
    super.dispose();
  }

  int _available(Product p) {
    final original = widget.receipt.lines
        .where((l) => l.productId == p.id)
        .fold<int>(0, (s, l) => s + l.totalPiecesDeducted);
    final committed = _rows
        .where((r) => r.productId == p.id)
        .fold<int>(0, (s, r) => s + r.quantity * r.pieces);
    return p.stock + (_syncStock ? original : 0) - committed;
  }

  void _change(VoidCallback change) {
    setState(() {
      change();
      _error = null;
    });
  }

  void _add(Product p, String unit) {
    var added = false;
    _change(() {
      final index = _rows.indexWhere(
          (r) => r.productId == p.id && r.unit == unit && !r.isFreebie);
      if (index >= 0) {
        _rows[index].quantity++;
      } else {
        _rows.add(_EditRow.added(p, unit));
        added = true;
      }
    });
    if (added) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_saleScroll.hasClients) {
          _saleScroll.animateTo(_saleScroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut);
        }
      });
    }
  }

  Future<void> _save() async {
    final cash = widget.receipt.sale.method == 'cash'
        ? double.tryParse(_cash.text.trim())
        : 0.0;
    if (cash == null ||
        !cash.isFinite ||
        cash < 0 ||
        (widget.receipt.sale.method == 'cash' && cash < _total)) {
      setState(() {
        _error = 'Cash received must cover the updated total.';
        _showSettings = true;
        _showProducts = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_saleScroll.hasClients) _saleScroll.jumpTo(0);
      });
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await DatabaseHelper.instance.updateSale(
        widget.receipt,
        [
          for (final r in _rows)
            SaleEditLine(
              saleItemId: r.original?.id,
              productId: r.productId,
              unitType: r.unit,
              quantity: r.quantity,
            )
        ],
        syncStock: _syncStock,
        cashReceived: cash,
      );
      // The next reprint must read the corrected sale.
      try {
        await const ReceiptSnapshotRepository().remove(widget.receipt.sale.id);
      } catch (_) {}
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final products = context.watch<AppState>().products;
    final buttonText = sans(15, w: FontWeight.w700);
    return Theme(
      data: Theme.of(context).copyWith(
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(textStyle: buttonText),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(textStyle: buttonText),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(textStyle: buttonText),
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: SegmentedButton.styleFrom(
            textStyle: sans(14, w: FontWeight.w700),
          ),
        ),
      ),
      child: PopScope(
        canPop: !_saving,
        child: Dialog(
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          backgroundColor: c.surface,
          clipBehavior: Clip.antiAlias,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          child: SizedBox(
            width: 1080,
            child: LayoutBuilder(builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              final compact = constraints.maxHeight < 340;
              return SizedBox(
                height: math.min(740, constraints.maxHeight),
                child: Column(children: [
                  if (!compact) _header(),
                  if (!wide && !compact) _tabs(),
                  Expanded(
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                                Expanded(flex: 6, child: _salePane()),
                                VerticalDivider(width: 1, color: c.border),
                                Expanded(
                                    flex: 4,
                                    child:
                                        _catalog(products, compact: compact)),
                              ])
                        : _showProducts
                            ? _catalog(products, compact: compact)
                            : _salePane(),
                  ),
                  if (compact)
                    TextButton.icon(
                      onPressed: () => FocusScope.of(context).unfocus(),
                      icon: const Icon(Icons.keyboard_hide),
                      label: const Text('Done typing'),
                    )
                  else
                    _footer(wide),
                ]),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 16, 12, 16),
      decoration:
          BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
              color: c.accentSoft, borderRadius: BorderRadius.circular(12)),
          child: Icon(Icons.receipt_long_outlined, color: c.accent),
        ),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Edit sale', style: sans(22, w: FontWeight.w800, color: c.text)),
          Text.rich(TextSpan(
            style: sans(13, w: FontWeight.w500, color: c.muted),
            children: [
              TextSpan(
                text: saleCode(widget.receipt.sale.id),
                style: mono(13, w: FontWeight.w700, color: c.text),
              ),
              TextSpan(text: '  •  ${dateTimeLabel(widget.receipt.sale.time)}'),
            ],
          )),
        ])),
        IconButton(
            tooltip: 'Close',
            onPressed: _saving ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.close)),
      ]),
    );
  }

  Widget _tabs() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: SegmentedButton<bool>(
          segments: [
            ButtonSegment(
                value: false, label: Text('Sale items (${_rows.length})')),
            const ButtonSegment(value: true, label: Text('Add products')),
          ],
          selected: {_showProducts},
          onSelectionChanged:
              _saving ? null : (v) => setState(() => _showProducts = v.first),
        ),
      );

  Widget _salePane() {
    final c = context.c;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
        child: Row(children: [
          Expanded(
              child: Text('Sale items',
                  style: sans(17, w: FontWeight.w800, color: c.text))),
          TextButton.icon(
            onPressed: _saving
                ? null
                : () => setState(() => _showSettings = !_showSettings),
            icon: const Icon(Icons.tune, size: 18),
            label: const Text('Payment & stock'),
          ),
        ]),
      ),
      Expanded(
          child: ListView(
        controller: _saleScroll,
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
        children: [
          if (_showSettings) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: c.surfaceAlt, borderRadius: BorderRadius.circular(12)),
              child: Column(children: [
                if (widget.receipt.sale.method == 'cash')
                  TextField(
                    controller: _cash,
                    enabled: !_saving,
                    style: mono(15, w: FontWeight.w600, color: c.text),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                        labelText: 'Cash received',
                        labelStyle:
                            sans(14, w: FontWeight.w600, color: c.muted),
                        border: const OutlineInputBorder()),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Adjust inventory',
                      style: sans(15, w: FontWeight.w700, color: c.text)),
                  subtitle: Text('Update stock for quantity changes',
                      style: sans(13, w: FontWeight.w500, color: c.muted)),
                  value: _syncStock,
                  onChanged:
                      _saving ? null : (v) => _change(() => _syncStock = v),
                ),
              ]),
            ),
            const SizedBox(height: 10),
          ],
          if (_rows.isEmpty)
            Padding(
                padding: const EdgeInsets.all(20),
                child: Text('Add a product to start the sale.',
                    style: sans(15, color: c.muted))),
          for (final r in _rows) ...[
            _itemCard(r),
            const SizedBox(height: 8),
          ],
        ],
      )),
    ]);
  }

  Widget _itemCard(_EditRow r) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: Text(r.name,
                  style: sans(15, w: FontWeight.w700, color: c.text))),
          IconButton(
            tooltip: 'Remove ${r.name}',
            visualDensity: VisualDensity.compact,
            onPressed: _saving ? null : () => _change(() => _rows.remove(r)),
            icon: Icon(Icons.delete_outline, color: c.muted, size: 20),
          ),
        ]),
        Text.rich(TextSpan(
          style: sans(13, w: FontWeight.w500, color: c.muted),
          children: [
            TextSpan(
                text:
                    '${r.isFreebie ? 'FREEBIE  •  ' : ''}${r.unit == 'pack' ? 'Pack' : 'Piece'}  •  '),
            TextSpan(
              text: money(r.price),
              style: mono(13, w: FontWeight.w600, color: c.muted),
            ),
            const TextSpan(text: ' each'),
          ],
        )),
        const SizedBox(height: 8),
        Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            children: [
              _QuantityControl(
                key: ObjectKey(r),
                value: r.quantity,
                enabled: !_saving,
                onChanged: (v) => _change(() => r.quantity = v),
              ),
              Text(money(r.price * r.quantity),
                  style: mono(15, w: FontWeight.w700, color: c.text)),
            ]),
      ]),
    );
  }

  Widget _catalog(List<Product> inventory, {bool compact = false}) {
    final c = context.c;
    final products = inventory
        .where((p) =>
            p.name.toLowerCase().contains(_query) ||
            p.category.toLowerCase().contains(_query))
        .toList();
    return Container(
      color: c.surfaceAlt,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!compact) ...[
              Text('Add products',
                  style: sans(17, w: FontWeight.w800, color: c.text)),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _search,
              enabled: !_saving,
              style: sans(15, w: FontWeight.w600, color: c.text),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search name or category',
                hintStyle: sans(14, w: FontWeight.w500, color: c.muted),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close)),
                filled: true,
                fillColor: c.surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: c.border)),
              ),
            ),
          ]),
        ),
        Expanded(
            child: products.isEmpty
                ? Center(
                    child: Text('No matching products',
                        style: sans(14, color: c.muted)))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                    itemCount: products.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _productCard(products[i]),
                  )),
      ]),
    );
  }

  Widget _productCard(Product p) {
    final c = context.c;
    final available = _available(p);
    final units = _rows
        .where((r) => r.productId == p.id)
        .fold<int>(0, (s, r) => s + r.quantity);
    Widget addButton(String unit, double price, bool enabled) =>
        OutlinedButton.icon(
          onPressed: !_saving && enabled ? () => _add(p, unit) : null,
          icon: const Icon(Icons.add, size: 16),
          label: Text('${unit == 'pack' ? 'Pack' : 'Piece'} ${money(price)}'),
          style: OutlinedButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(p.name, style: sans(15, w: FontWeight.w700, color: c.text)),
        const SizedBox(height: 3),
        Text('${p.category}  •  ${math.max(0, available)} pieces available',
            style: sans(12, color: c.muted)),
        if (units > 0)
          Text('$units in sale',
              style: sans(12, w: FontWeight.w700, color: c.success)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, children: [
          addButton('piece', p.price, available >= 1),
          if (p.hasPack && p.packSize > 0)
            addButton('pack', p.packPrice, available >= p.packSize),
        ]),
      ]),
    );
  }

  Widget _footer(bool wide) {
    final c = context.c;
    final summary = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$_units units  •  Discount ${money(_discount)}',
              style: sans(12, color: c.muted)),
          Text(money(_total),
              style: mono(24, w: FontWeight.w800, color: c.text)),
        ]);
    final actions = Wrap(spacing: 8, children: [
      TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel')),
      FilledButton.icon(
          onPressed: _saving || _rows.isEmpty ? null : _save,
          icon: const Icon(Icons.check),
          label: Text(_saving ? 'Saving…' : 'Save changes')),
    ]);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
      decoration: BoxDecoration(
          color: c.surface, border: Border(top: BorderSide(color: c.border))),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null)
              Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error!, style: sans(13, color: c.accent))),
            if (wide)
              Row(children: [Expanded(child: summary), actions])
            else ...[
              summary,
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerRight, child: actions),
            ],
          ]),
    );
  }
}

class _QuantityControl extends StatefulWidget {
  final int value;
  final bool enabled;
  final ValueChanged<int> onChanged;
  const _QuantityControl(
      {super.key,
      required this.value,
      required this.enabled,
      required this.onChanged});

  @override
  State<_QuantityControl> createState() => _QuantityControlState();
}

class _QuantityControlState extends State<_QuantityControl> {
  late final _controller = TextEditingController(text: '${widget.value}');
  @override
  void didUpdateWidget(covariant _QuantityControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value &&
        _controller.text != '${widget.value}') {
      _controller.text = '${widget.value}';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      decoration: BoxDecoration(
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
            tooltip: 'Decrease quantity',
            visualDensity: VisualDensity.compact,
            onPressed: !widget.enabled || widget.value <= 1
                ? null
                : () => widget.onChanged(widget.value - 1),
            icon: const Icon(Icons.remove, size: 18)),
        SizedBox(
            width: 48,
            child: TextField(
              controller: _controller,
              enabled: widget.enabled,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              style: mono(15, w: FontWeight.w700, color: c.text),
              decoration: const InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero),
              onChanged: (v) {
                final n = int.tryParse(v);
                if (n != null && n > 0) widget.onChanged(n);
              },
              onTapOutside: (_) => _reset(),
              onSubmitted: (_) => _reset(),
            )),
        IconButton(
            tooltip: 'Increase quantity',
            visualDensity: VisualDensity.compact,
            onPressed: widget.enabled
                ? () => widget.onChanged(widget.value + 1)
                : null,
            icon: const Icon(Icons.add, size: 18)),
      ]),
    );
  }

  void _reset() {
    _controller.text = '${widget.value}';
  }
}
