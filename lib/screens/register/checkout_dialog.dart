import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/payment_method.dart';
import '../../state/app_state.dart';
import '../../widgets/keypad.dart';
import '../../widgets/ui.dart';
import 'freebie_picker.dart';
import 'sale_complete_dialog.dart';

Future<void> showCheckout(BuildContext context,
    {bool focusDiscount = false}) async {
  final result = await showAppDialog<CheckoutResult>(
    context,
    dismissible: false,
    maxWidth: 1000,
    builder: (_) => CheckoutDialog(focusDiscount: focusDiscount),
  );
  if (result != null && result.ok && context.mounted) {
    await showSaleComplete(context, result);
  }
}

enum _Field { discount, cash }

class CheckoutDialog extends StatefulWidget {
  final bool focusDiscount;
  const CheckoutDialog({super.key, this.focusDiscount = false});
  @override
  State<CheckoutDialog> createState() => _CheckoutDialogState();
}

class _CheckoutDialogState extends State<CheckoutDialog> {
  String _discountStr = '';
  String _cashStr = '';
  late _Field _active = widget.focusDiscount ? _Field.discount : _Field.cash;
  bool _cashMethod = true;
  PaymentMethod _nonCashMethod = PaymentMethod.eWallet;
  bool _busy = false;
  String? _error;

  double get _discountValue => double.tryParse(_discountStr) ?? 0;
  double get _cash => double.tryParse(_cashStr) ?? 0;

  double _discount(double subtotal) {
    var d = _discountValue;
    if (d > subtotal) d = subtotal;
    if (d < 0) d = 0;
    return round2(d);
  }

  void _key(String k) {
    setState(() {
      var s = _active == _Field.discount ? _discountStr : _cashStr;
      if (k == 'back') {
        if (s.isNotEmpty) s = s.substring(0, s.length - 1);
      } else if (k == '.') {
        if (!s.contains('.')) s = s.isEmpty ? '0.' : '$s.';
      } else {
        if (s == '0') s = '';
        final dot = s.indexOf('.');
        if (dot >= 0 && s.length - dot > 2) return;
        if (s.length >= 9) return;
        s += k;
      }
      if (_active == _Field.discount) {
        _discountStr = s;
      } else {
        _cashStr = s;
      }
    });
  }

  Future<void> _confirm(AppState s) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final discount = _discount(s.cartTotal);
    final input = CheckoutInput(
      discountType: discount <= 0 ? DiscountType.none : DiscountType.amount,
      discountValue: discount,
      paymentMethod: (_cashMethod ? PaymentMethod.cash : _nonCashMethod).name,
      cashReceived: _cashMethod ? _cash : 0,
    );
    final res = await s.checkout(input);
    if (!mounted) return;
    if (res.ok) {
      Navigator.pop(context, res);
    } else {
      setState(() {
        _busy = false;
        _error = res.error;
      });
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 8),
        child: Label(t),
      );

  Widget _amountBox(String label, String value, String unit, _Field f) {
    final c = context.c;
    final on = _active == f;
    return Expanded(
      child: TapCard(
        onTap: () => setState(() => _active = f),
        color: on ? c.accentSoft : c.surfaceAlt,
        borderColor: on ? c.accent : c.border,
        borderWidth: on ? 1.8 : 1,
        radius: 14,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: sans(12.5, w: FontWeight.w600, color: c.muted)),
          const SizedBox(height: 2),
          Text('${value.isEmpty ? '0' : value}$unit',
              maxLines: 1, style: mono(26, w: FontWeight.w800)),
        ]),
      ),
    );
  }

  Widget _row(String a, String b, {Color? color}) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Text(a, style: sans(14.5, color: c.muted)),
        const Spacer(),
        Text(b, style: mono(15, w: FontWeight.w700, color: color)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = context.watch<AppState>();
    final subtotal = s.cartTotal;
    final discount = _discount(subtotal);
    final total = round2(subtotal - discount);
    final change = round2(_cash - total);
    final short = _cashMethod && _cash + 0.004 < total;
    final canConfirm = !_busy && s.cart.isNotEmpty && !short;
    final h = (MediaQuery.of(context).size.height - 40)
        .clamp(480.0, 740.0)
        .toDouble();

    final left = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(26, 22, 20, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Payment', style: sans(24, w: FontWeight.w800))),
          IconBtn(
              icon: Icons.close_rounded,
              onTap: _busy ? null : () => Navigator.pop(context)),
        ]),
        TextButton.icon(
          onPressed: _busy ? null : () => showFreebiePicker(context, s),
          icon: const Icon(Icons.card_giftcard_outlined),
          label: const Text('Add Freebies'),
        ),
        _label('Discount'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          Pill(
              label: 'None',
              selected: _discountStr.isEmpty,
              onTap: () => setState(() => _discountStr = '')),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _amountBox('Discount amount', _discountStr,
              _discountStr.isEmpty ? '' : ' $kCurrency', _Field.discount),
          if (_cashMethod) ...[
            const SizedBox(width: 12),
            _amountBox('Cash received', _cashStr, '', _Field.cash),
          ],
        ]),
        _label('Payment method'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          Pill(
              label: 'Cash',
              icon: Icons.payments_outlined,
              selected: _cashMethod,
              onTap: () => setState(() {
                    _cashMethod = true;
                    _active = _Field.cash;
                  })),
          Pill(
              label: 'Non-cash',
              icon: Icons.credit_card_rounded,
              selected: !_cashMethod,
              onTap: () => setState(() {
                    _cashMethod = false;
                    _active = _Field.discount;
                  })),
        ]),
        if (!_cashMethod)
          Wrap(spacing: 8, children: [
            for (final method in const [
              PaymentMethod.eWallet,
              PaymentMethod.card,
              PaymentMethod.bankTransfer,
            ])
              Pill(
                label: switch (method) {
                  PaymentMethod.eWallet => 'GCash / Maya',
                  PaymentMethod.card => 'Card',
                  _ => 'Bank transfer',
                },
                selected: _nonCashMethod == method,
                onTap: () => setState(() => _nonCashMethod = method),
              ),
          ]),
        if (_cashMethod) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            Pill(
                label: 'Exact',
                selected: false,
                onTap: () => setState(() {
                      _cashStr = plainNum(total);
                      _active = _Field.cash;
                    })),
            for (final v in const [100, 200, 500, 1000])
              Pill(
                  label: money(v.toDouble()).replaceAll('.00', ''),
                  selected: false,
                  onTap: () => setState(() {
                        _cashStr = '$v';
                        _active = _Field.cash;
                      })),
          ]),
        ],
        const SizedBox(height: 16),
        NumPad(onKey: _key),
      ]),
    );

    final right = Container(
      margin: const EdgeInsets.all(14),
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Label('Summary'),
        const SizedBox(height: 8),
        _row('Subtotal', money(subtotal)),
        if (s.cart.values.any((l) => l.isFreebie))
          _row('Freebies',
              '${s.cart.values.where((l) => l.isFreebie).fold<int>(0, (n, l) => n + l.qty)} units'),
        _row('Discount', discount > 0 ? '-${money(discount)}' : money(0),
            color: discount > 0 ? c.success : null),
        const SizedBox(height: 10),
        const Hairline(),
        const SizedBox(height: 14),
        Text('Total due',
            style: sans(14.5, w: FontWeight.w600, color: c.muted)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(money(total), style: mono(44, w: FontWeight.w800)),
        ),
        const SizedBox(height: 14),
        if (_cashMethod) ...[
          _row('Cash received', money(_cash)),
          const SizedBox(height: 8),
          if (short)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                  _cashStr.isEmpty
                      ? 'Enter the cash received'
                      : 'Short by ${money(total - _cash)}',
                  style: sans(20, w: FontWeight.w800, color: c.accent)),
            )
          else ...[
            Text('Change',
                style: sans(14.5, w: FontWeight.w600, color: c.muted)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(money(change),
                  style: mono(40, w: FontWeight.w800, color: c.success)),
            ),
          ],
        ] else
          Text('The card or e-wallet payment is recorded as paid in full.',
              style: sans(14.5, color: c.muted, h: 1.45)),
        const SizedBox(height: 20),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(_error!,
                style: sans(13.5, w: FontWeight.w700, color: c.accent)),
          ),
        PrimaryButton(
          label: _busy ? 'Saving…' : 'Complete sale',
          icon: Icons.check_rounded,
          height: 58,
          fontSize: 17,
          expand: true,
          onPressed: canConfirm ? () => _confirm(s) : null,
        ),
      ]),
    );

    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 700) {
        return SingleChildScrollView(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            left,
            right,
          ]),
        );
      }
      return SizedBox(
        height: h,
        child: Row(children: [
          Expanded(flex: 11, child: left),
          Expanded(flex: 9, child: SingleChildScrollView(child: right)),
        ]),
      );
    });
  }
}
