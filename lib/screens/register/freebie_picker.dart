import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';

Future<void> showFreebiePicker(BuildContext context, AppState state) async {
  await showAppDialog<void>(
    context,
    maxWidth: 680,
    builder: (_) => _FreebiePicker(state: state),
  );
}

class _FreebiePicker extends StatefulWidget {
  final AppState state;
  const _FreebiePicker({required this.state});

  @override
  State<_FreebiePicker> createState() => _FreebiePickerState();
}

class _FreebiePickerState extends State<_FreebiePicker> {
  final _search = TextEditingController();
  String _query = '';
  bool _selectedOnly = false;
  String? _error;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  CartLine? _line(Product product, String unit) {
    for (final line in widget.state.cart.values) {
      if (line.isFreebie &&
          line.product.id == product.id &&
          line.unitType == unit) {
        return line;
      }
    }
    return null;
  }

  void _change(Product product, String unit, int delta) {
    String? error;
    if (delta > 0) {
      error = widget.state.addToCart(product, unitType: unit, isFreebie: true);
    } else {
      final line = _line(product, unit);
      if (line != null) widget.state.decrement(line);
    }
    setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final freebies =
        widget.state.cart.values.where((line) => line.isFreebie).toList();
    final selectedIds = freebies.map((line) => line.product.id).toSet();
    final pieces =
        freebies.fold<int>(0, (sum, line) => sum + line.totalPiecesDeducted);
    final products = widget.state.products.where((p) {
      return (!_selectedOnly || selectedIds.contains(p.id)) &&
          (p.name.toLowerCase().contains(_query) ||
              p.category.toLowerCase().contains(_query));
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return LayoutBuilder(builder: (context, constraints) {
      final height = math.min(640.0, constraints.maxHeight);
      final compact = height < 420;
      return SizedBox(
        width: 680,
        height: height,
        child: Column(children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, compact ? 8 : 18, 12, 8),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.card_giftcard_outlined, color: c.accent),
                const SizedBox(width: 10),
                Expanded(
                  child:
                      Text('Add Freebies', style: sans(22, w: FontWeight.w800)),
                ),
                IconButton(
                  tooltip: 'Close freebie picker',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ]),
              if (!compact)
                Text('Choose products and quantities to give away.',
                    style: sans(14, color: c.muted)),
              const SizedBox(height: 10),
              TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => FocusScope.of(context).unfocus(),
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Search name or category',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close),
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FilterChip(
                label: Text('Selected (${selectedIds.length})'),
                selected: _selectedOnly,
                onSelected: (v) => setState(() => _selectedOnly = v),
              ),
            ]),
          ),
          Divider(height: 1, color: c.border),
          Expanded(
            child: products.isEmpty
                ? Center(
                    child: Text(
                      _selectedOnly && selectedIds.isEmpty
                          ? 'No freebies selected yet'
                          : 'No matching products',
                      style: sans(14, color: c.muted),
                    ),
                  )
                : ListView.separated(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    itemCount: products.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, color: c.border),
                    itemBuilder: (_, i) {
                      final p = products[i];
                      final remaining =
                          p.stock - widget.state.committedPieces(p);
                      final selected = selectedIds.contains(p.id);
                      final controls = Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          _QuantityStepper(
                            label: 'Piece',
                            quantity: _line(p, 'piece')?.qty ?? 0,
                            canAdd: remaining >= 1,
                            onChange: (d) => _change(p, 'piece', d),
                          ),
                          if (p.hasPack && p.packSize > 0)
                            _QuantityStepper(
                              label: 'Pack · ${p.packSize} pcs',
                              quantity: _line(p, 'pack')?.qty ?? 0,
                              canAdd: remaining >= p.packSize,
                              onChange: (d) => _change(p, 'pack', d),
                            ),
                        ],
                      );
                      final name = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, style: sans(16, w: FontWeight.w700)),
                          Text(
                            remaining > 0
                                ? '$remaining pcs available'
                                : 'No stock available',
                            style: sans(13, color: c.muted),
                          ),
                        ],
                      );
                      return Container(
                        color: selected ? c.accentSoft : null,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        child: LayoutBuilder(builder: (_, row) {
                          final hasPack = p.hasPack && p.packSize > 0;
                          if (row.maxWidth >= (hasPack ? 600 : 440)) {
                            return Row(children: [
                              Expanded(child: name),
                              const SizedBox(width: 12),
                              controls,
                            ]);
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              name,
                              const SizedBox(height: 8),
                              controls,
                            ],
                          );
                        }),
                      );
                    },
                  ),
          ),
          Divider(height: 1, color: c.border),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null)
                    Text(_error!, style: sans(13, color: c.accent)),
                  Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              '$pieces freebie ${pieces == 1 ? 'piece' : 'pieces'}',
                              style: sans(16, w: FontWeight.w800)),
                          Text('No charge · stock will be deducted',
                              style: sans(12, color: c.muted)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.check),
                      label: const Text('Done'),
                    ),
                  ]),
                ]),
          ),
        ]),
      );
    });
  }
}

class _QuantityStepper extends StatelessWidget {
  final String label;
  final int quantity;
  final bool canAdd;
  final ValueChanged<int> onChange;
  const _QuantityStepper({
    required this.label,
    required this.quantity,
    required this.canAdd,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: quantity > 0 ? c.accent : c.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.only(left: 10, right: 4),
          child:
              Text(label, style: sans(13, w: FontWeight.w600, color: c.muted)),
        ),
        IconButton(
          tooltip: 'Remove $label',
          visualDensity: VisualDensity.compact,
          onPressed: quantity > 0 ? () => onChange(-1) : null,
          icon: const Icon(Icons.remove, size: 18),
        ),
        SizedBox(
          width: 24,
          child: Text('$quantity',
              textAlign: TextAlign.center, style: mono(15, w: FontWeight.w800)),
        ),
        IconButton(
          tooltip: 'Add $label',
          visualDensity: VisualDensity.compact,
          onPressed: canAdd ? () => onChange(1) : null,
          icon: Icon(Icons.add, size: 18, color: canAdd ? c.accent : null),
        ),
      ]),
    );
  }
}
