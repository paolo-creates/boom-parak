import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:pos_2l/core/theme.dart';
import 'package:pos_2l/data/models.dart';
import 'package:pos_2l/screens/inventory/inventory_screen.dart';
import 'package:pos_2l/screens/register/register_screen.dart';
import 'package:pos_2l/state/app_state.dart';

void main() {
  for (final size in [
    const Size(320, 800),
    const Size(420, 900),
    const Size(768, 1024),
    const Size(900, 1200),
    const Size(1024, 800),
  ]) {
    final width = size.width;
    testWidgets('Register and stockroom fit at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState()
        ..products = const [
          Product(
              id: 1,
              name: 'Sample product',
              category: 'General',
              cost: 10,
              price: 25,
              stock: 12,
              reorderLevel: 2),
        ];
      addTearDown(state.dispose);
      Widget screen(Widget child) => ChangeNotifierProvider.value(
            value: state,
            child: MaterialApp(
                theme: buildTheme(dark: false), home: Scaffold(body: child)),
          );
      await tester.pumpWidget(screen(const RegisterScreen()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (width < 1000) {
        await tester.tap(find.textContaining('View sale'));
        await tester.pumpAndSettle();
        expect(find.text('Current sale'), findsOneWidget);
        expect(tester.takeException(), isNull);
        Navigator.of(tester.element(find.text('Current sale'))).pop();
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(screen(const InventoryScreen()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Sample product'), findsOneWidget);
    });
  }
}
