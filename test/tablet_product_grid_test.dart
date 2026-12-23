import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:pos_2l/core/theme.dart';
import 'package:pos_2l/data/models.dart';
import 'package:pos_2l/screens/register/product_card.dart';
import 'package:pos_2l/screens/register/register_screen.dart';
import 'package:pos_2l/state/app_state.dart';

void main() {
  for (final size in [
    const Size(900, 600),
    const Size(1024, 768),
    const Size(1280, 800),
    const Size(1600, 1000)
  ]) {
    testWidgets('Landscape tablet shows three product cards per row at $size',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState()
        ..products = List.generate(
            6,
            (i) => Product(
                  id: i + 1,
                  name: 'Sample product $i',
                  category: 'General',
                  cost: 10,
                  price: 20,
                  stock: 2,
                  reorderLevel: 3,
                ));
      addTearDown(state.dispose);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
            theme: buildTheme(dark: false),
            home: const Scaffold(body: RegisterScreen())),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final cards = find.byType(ProductCard);
      expect(cards.evaluate().length, greaterThanOrEqualTo(4));
      final first = tester.getTopLeft(cards.at(0));
      final second = tester.getTopLeft(cards.at(1));
      final third = tester.getTopLeft(cards.at(2));
      final fourth = tester.getTopLeft(cards.at(3));
      expect(second.dy, closeTo(first.dy, 1));
      expect(third.dy, closeTo(first.dy, 1));
      expect(third.dx, greaterThan(second.dx));
      expect(fourth.dy, greaterThan(first.dy));
    });
  }
}
