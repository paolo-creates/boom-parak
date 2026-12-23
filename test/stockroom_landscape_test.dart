import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:pos_2l/core/theme.dart';
import 'package:pos_2l/data/models.dart';
import 'package:pos_2l/screens/inventory/inventory_screen.dart';
import 'package:pos_2l/state/app_state.dart';

void main() {
  for (final size in [
    const Size(640, 320),
    const Size(840, 360),
    const Size(1024, 440)
  ]) {
    testWidgets('Stockroom scrolls in landscape at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final state = AppState()
        ..products = List.generate(
            60,
            (i) => Product(
                  id: i + 1,
                  name: 'Product ${i.toString().padLeft(2, '0')}',
                  category: 'General',
                  cost: 10,
                  price: 20,
                  stock: 5,
                  reorderLevel: 2,
                ));
      addTearDown(state.dispose);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
            theme: buildTheme(dark: false),
            home: const Scaffold(body: InventoryScreen())),
      ));
      await tester.pumpAndSettle();
      final scrollable = find.byType(Scrollable).first;
      expect(find.byType(CustomScrollView), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Product 59'), 500,
          scrollable: scrollable, maxScrolls: 80);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.byType(TextField), -500,
          scrollable: scrollable, maxScrolls: 80);
      await tester.ensureVisible(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 160);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Product 42');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
          find.byWidgetPredicate((w) => w is Text && w.data == 'Product 42'),
          200,
          scrollable: scrollable);
      expect(find.byWidgetPredicate((w) => w is Text && w.data == 'Product 42'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
