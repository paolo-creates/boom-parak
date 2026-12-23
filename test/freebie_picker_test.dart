import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_2l/core/theme.dart';
import 'package:pos_2l/data/models.dart';
import 'package:pos_2l/screens/register/freebie_picker.dart';
import 'package:pos_2l/state/app_state.dart';

void main() {
  testWidgets('Search, select, adjust and review freebies on a narrow screen',
      (tester) async {
    tester.view.physicalSize = const Size(420, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = AppState()
      ..products = const [
        Product(
            id: 1,
            name: 'Alpha',
            category: 'A',
            cost: 1,
            price: 5,
            stock: 4,
            reorderLevel: 0,
            hasPack: true,
            packSize: 3,
            packPrice: 12),
        Product(
            id: 2,
            name: 'Beta',
            category: 'B',
            cost: 1,
            price: 5,
            stock: 2,
            reorderLevel: 0),
      ];
    addTearDown(state.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(dark: false),
      home: Builder(
          builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showFreebiePicker(context, state),
                  child: const Text('Open'),
                ),
              )),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Alpha');
    await tester.pumpAndSettle();
    expect(find.text('Beta'), findsNothing);
    await tester.tap(find.byTooltip('Add Pack · 3 pcs'));
    await tester.pumpAndSettle();
    expect(find.text('3 freebie pieces'), findsOneWidget);
    await tester.tap(find.byTooltip('Add Piece'));
    await tester.pumpAndSettle();
    expect(find.text('4 freebie pieces'), findsOneWidget);
    expect(state.cartTotal, 0);
    await tester.tap(find.byTooltip('Remove Piece'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Selected (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Beta'), findsNothing);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(state.committedPieces(state.products.first), 3);
    expect(tester.takeException(), isNull);
  });
}
