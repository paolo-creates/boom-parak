import 'package:flutter_test/flutter_test.dart';
import 'package:pos_2l/data/payment_method.dart';

void main() {
  test('drawer opens only for enabled cash payments', () {
    for (final method in PaymentMethod.values) {
      expect(DrawerPolicy.shouldOpen(method, enabled: false), isFalse);
      expect(DrawerPolicy.shouldOpen(method, enabled: true),
          method == PaymentMethod.cash);
    }
  });

  test('normalizes payment names for checkout', () {
    expect(PaymentMethod.normalize(' Cash '), PaymentMethod.cash);
    expect(
        PaymentMethod.normalize('bank_transfer'), PaymentMethod.bankTransfer);
    expect(PaymentMethod.normalize('GCash').databaseValue, 'other');
    expect(PaymentMethod.normalize('unknown'), PaymentMethod.unknown);
  });
}
