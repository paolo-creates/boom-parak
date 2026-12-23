import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';

Future<void> showProductForm(BuildContext context, {Product? product}) =>
    showAppDialog<void>(
      context,
      dismissible: false,
      maxWidth: 640,
      builder: (_) => _ProductForm(product: product),
    );

Future<void> showRestock(BuildContext context, Product product) =>
    showAppDialog<void>(
      context,
      maxWidth: 460,
      builder: (_) => _RestockDialog(product: product),
    );

InputDecoration _deco(BuildContext context, String label, {String? prefix}) {
  final c = context.c;
  OutlineInputBorder b(Color color, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: w));
  return InputDecoration(
    labelText: label,
    prefixText: prefix,
    prefixStyle: mono(16, color: c.muted),
    labelStyle: sans(14.5, w: FontWeight.w500, color: c.muted),
    floatingLabelStyle: sans(14.5, w: FontWeight.w700, color: c.text),
    filled: true,
    fillColor: c.surfaceAlt,
    errorStyle: sans(12.5, w: FontWeight.w600, color: c.accent),
    border: b(c.border, 1),
    enabledBorder: b(c.border, 1),
    focusedBorder: b(c.accent, 1.8),
    errorBorder: b(c.accent, 1.2),
    focusedErrorBorder: b(c.accent, 1.8),
  );
}

String? _required(String? v) =>
    (v == null || v.trim().isEmpty) ? 'Required' : null;
String? _validMoney(String? v) {
  final d = double.tryParse((v ?? '').trim());
  return (d == null || d < 0) ? 'Enter an amount' : null;
}

String? _validInt(String? v) {
  final d = int.tryParse((v ?? '').trim());
  return (d == null || d < 0) ? 'Whole number' : null;
}

class _ProductForm extends StatefulWidget {
  final Product? product;
  const _ProductForm({this.product});
  @override
  State<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<_ProductForm> {
  final _key = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?.name ?? '');
  late final _cat = TextEditingController(text: widget.product?.category ?? '');
  late final _cost = TextEditingController(
      text: widget.product == null ? '' : plainNum(widget.product!.cost));
  late final _price = TextEditingController(
      text: widget.product == null ? '' : plainNum(widget.product!.price));
  late final _stock = TextEditingController(
      text: widget.product == null ? '' : '${widget.product!.stock}');
  late final _reorder = TextEditingController(
      text: '${widget.product?.reorderLevel ?? kDefaultReorderLevel}');
  late final _packSize =
      TextEditingController(text: '${widget.product?.packSize ?? 1}');
  late final _packPrice = TextEditingController(
      text: widget.product == null ? '' : plainNum(widget.product!.packPrice));
  bool _hasPack = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _cat.dispose();
    _cost.dispose();
    _price.dispose();
    _stock.dispose();
    _reorder.dispose();
    _packSize.dispose();
    _packPrice.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _busy = true);
    final s = context.read<AppState>();
    await s.saveProduct(Product(
      id: widget.product?.id,
      name: _name.text.trim(),
      category: _cat.text.trim(),
      cost: double.parse(_cost.text.trim()),
      price: double.parse(_price.text.trim()),
      stock: int.parse(_stock.text.trim()),
      reorderLevel: int.parse(_reorder.text.trim()),
      hasPack: _hasPack,
      packSize: _hasPack ? int.parse(_packSize.text.trim()) : 1,
      packPrice: _hasPack ? double.parse(_packPrice.text.trim()) : 0,
    ));
    if (mounted) Navigator.pop(context);
  }

  Widget _text(TextEditingController c, String label,
      {String? Function(String?)? validator,
      bool decimal = false,
      bool integer = false,
      String? prefix,
      bool autofocus = false}) {
    final numeric = decimal || integer;
    return TextFormField(
      controller: c,
      validator: validator,
      autofocus: autofocus,
      cursorColor: context.c.accent,
      style:
          numeric ? mono(17, w: FontWeight.w700) : sans(16, w: FontWeight.w600),
      textCapitalization:
          numeric ? TextCapitalization.none : TextCapitalization.words,
      keyboardType: numeric
          ? TextInputType.numberWithOptions(decimal: decimal)
          : TextInputType.text,
      inputFormatters: [
        if (integer) FilteringTextInputFormatter.digitsOnly,
        if (decimal) FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
      ],
      decoration: _deco(context, label, prefix: prefix),
      onChanged: (_) => setState(() {}),
    );
  }

  @override
  void initState() {
    super.initState();
    _hasPack = widget.product?.hasPack ?? false;
  }

  Widget _fields(Widget first, Widget second) =>
      LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < 420) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                first,
                const SizedBox(height: 14),
                second,
              ]);
        }
        return Row(children: [
          Expanded(child: first),
          const SizedBox(width: 14),
          Expanded(child: second),
        ]);
      });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final existing = context.read<AppState>().products;
    final cats = existing.map((p) => p.category).toSet().toList()..sort();
    final cost = double.tryParse(_cost.text) ?? 0;
    final price = double.tryParse(_price.text) ?? 0;
    final profit = price - cost;
    final margin = price > 0 ? profit / price * 100 : 0;

    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 16 : 28),
      child: Form(
        key: _key,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.product == null ? 'New product' : 'Edit product',
                style: sans(24, w: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
                'Prices and stock settings are shared across signed-in devices.',
                style: sans(13.5, color: c.muted)),
            const SizedBox(height: 20),
            _text(_name, 'Product name',
                validator: _required, autofocus: widget.product == null),
            const SizedBox(height: 14),
            _text(_cat, 'Category', validator: _required),
            if (cats.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final cat in cats)
                  Pill(
                    label: cat,
                    selected: _cat.text.trim() == cat,
                    onTap: () => setState(() => _cat.text = cat),
                  ),
              ]),
            ],
            const SizedBox(height: 14),
            _fields(
              _text(_cost, 'Cost price',
                  validator: _validMoney, decimal: true, prefix: '$kCurrency '),
              _text(_price, 'Selling price',
                  validator: _validMoney, decimal: true, prefix: '$kCurrency '),
            ),
            const SizedBox(height: 14),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Sell by pack', style: sans(15, w: FontWeight.w700)),
              subtitle: Text('Stock remains tracked in individual pieces.',
                  style: sans(12.5, color: c.muted)),
              value: _hasPack,
              activeThumbColor: c.accent,
              onChanged:
                  _busy ? null : (value) => setState(() => _hasPack = value),
            ),
            if (_hasPack) ...[
              _fields(
                _text(_packSize, 'Pieces per pack', validator: (v) {
                  final n = int.tryParse((v ?? '').trim());
                  return n == null || n <= 0
                      ? 'Enter a positive whole number'
                      : null;
                }, integer: true),
                _text(_packPrice, 'Pack price',
                    validator: _validMoney,
                    decimal: true,
                    prefix: '$kCurrency '),
              ),
            ],
            if (price > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(
                    'Profit per unit ${money(profit)}  •  margin ${margin.toStringAsFixed(0)}%',
                    style: mono(12.5,
                        w: FontWeight.w600,
                        color: profit < 0 ? c.accent : c.muted)),
              ),
            const SizedBox(height: 14),
            if (widget.product == null)
              _text(_stock, 'Starting stock quantity',
                  validator: _validInt, integer: true)
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Current stock: ${widget.product!.stock}. Use Restock to change it safely while other devices are selling.',
                  style: sans(13, color: c.muted),
                ),
              ),
            const SizedBox(height: 12),
            _text(_reorder, 'Warn when stock is at or below',
                validator: _validInt, integer: true),
            const SizedBox(height: 26),
            Wrap(
                alignment: WrapAlignment.end,
                spacing: 12,
                runSpacing: 8,
                children: [
                  SecondaryButton(
                      label: 'Cancel',
                      height: 50,
                      onPressed: _busy ? null : () => Navigator.pop(context)),
                  PrimaryButton(
                    label: _busy ? 'Saving…' : 'Save product',
                    icon: Icons.check_rounded,
                    height: 50,
                    onPressed: _busy ? null : _save,
                  ),
                ]),
          ],
        ),
      ),
    );
  }
}

class _RestockDialog extends StatefulWidget {
  final Product product;
  const _RestockDialog({required this.product});
  @override
  State<_RestockDialog> createState() => _RestockDialogState();
}

class _RestockDialogState extends State<_RestockDialog> {
  final _qty = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final n = int.tryParse(_qty.text.trim()) ?? 0;
    if (n <= 0) return;
    setState(() => _busy = true);
    await context.read<AppState>().restock(widget.product, n);
    if (mounted) {
      Navigator.pop(context);
      toast(context, 'Added $n to ${widget.product.name}.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Restock', style: sans(24, w: FontWeight.w800)),
          const SizedBox(height: 2),
          Text('${widget.product.name}  •  ${widget.product.stock} on hand',
              style: sans(14, color: c.muted)),
          const SizedBox(height: 18),
          TextField(
            controller: _qty,
            autofocus: true,
            cursorColor: c.accent,
            style: mono(22, w: FontWeight.w800),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: _deco(context, 'Units received'),
            onSubmitted: (_) => _apply(),
          ),
          const SizedBox(height: 24),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            SecondaryButton(
                label: 'Cancel',
                height: 50,
                onPressed: () => Navigator.pop(context)),
            const SizedBox(width: 12),
            PrimaryButton(
                label: 'Add stock',
                icon: Icons.add_rounded,
                height: 50,
                onPressed: _busy ? null : _apply),
          ]),
        ],
      ),
    );
  }
}
