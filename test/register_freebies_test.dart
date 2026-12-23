import 'package:flutter_test/flutter_test.dart';
import 'package:pos_2l/data/models.dart';
import 'package:pos_2l/state/app_state.dart';

Product product(int id, String name, int stock) => Product(
      id: id,
      name: name,
      category: 'Test',
      cost: 2,
      price: 10,
      stock: stock,
      reorderLevel: 0,
      hasPack: true,
      packSize: 3,
      packPrice: 25,
    );

void main() {
  test(
      'register sorts filtered products alphabetically without changing inventory',
      () {
    final state = AppState()
      ..products = [
        product(1, 'Zulu', 5),
        product(2, 'apple', 5),
        product(3, 'Berry', 5)
      ];
    expect(state.filtered.map((p) => p.name), ['apple', 'Berry', 'Zulu']);
    expect(state.products.first.name, 'Zulu');
    state.setQuery('b');
    expect(state.filtered.map((p) => p.name), ['Berry']);
    state.dispose();
  });

  test('paid and freebie lines share stock while only paid lines affect total',
      () {
    final p = product(1, 'Sample', 5);
    final state = AppState();
    expect(state.addToCart(p, unitType: 'pack'), isNull);
    expect(state.addToCart(p, unitType: 'piece', isFreebie: true), isNull);
    expect(state.cart.length, 2);
    expect(state.cartTotal, 25);
    expect(state.committedPieces(p), 4);
    final freebie = state.cart.values.firstWhere((l) => l.isFreebie);
    expect(state.increment(freebie), isNull);
    expect(state.committedPieces(p), 5);
    expect(state.increment(freebie), isNotNull);
    expect(state.cartTotal, 25);
    state.decrement(freebie);
    state.decrement(freebie);
    expect(state.cart.length, 1);
    expect(state.committedPieces(p), 3);
    state.dispose();
  });
}
