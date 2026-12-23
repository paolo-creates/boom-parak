import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:pos_2l/core/theme.dart';
import 'package:pos_2l/data/models.dart';
import 'package:pos_2l/screens/sales/sale_edit_dialog.dart';
import 'package:pos_2l/state/app_state.dart';

void main() {
  const product = Product(
    id: 2,
    name: 'Silver Fountain',
    category: 'Fountains',
    cost: 5,
    price: 10,
    stock: 50,
    reorderLevel: 5,
    hasPack: true,
    packSize: 5,
    packPrice: 45,
  );
  final receipt = Receipt(
    SaleSummary(
      id: 7,
      subtotal: 20,
      discount: 0,
      discountLabel: '',
      total: 20,
      cash: 100,
      change: 80,
      method: 'cash',
      time: DateTime.utc(2026, 12, 22, 8),
      items: 2,
    ),
    const [
      ReceiptLine('Original item', 2, 10,
          id: 1, productId: 1, totalPiecesDeducted: 2)
    ],
  );

  Future<void> openEditor(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = AppState()..products = [product];
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: state,
      child: MaterialApp(
        theme: buildTheme(dark: false),
        home: Builder(
            builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => SaleEditDialog(receipt: receipt),
                    ),
                    child: const Text('Open'),
                  ),
                )),
      ),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('Wide editor adds products without another dialog',
      (tester) async {
    await openEditor(tester, const Size(1200, 850));
    expect(find.text('Original item'), findsOneWidget);
    expect(find.text('Add products'), findsOneWidget);
    await tester.enterText(
      find.byWidgetPredicate((widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Search name or category'),
      'silver',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Pack '));
    await tester.pumpAndSettle();
    expect(find.text('Silver Fountain'), findsWidgets);
    expect(find.textContaining('3 units'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Narrow editor switches between items and catalog',
      (tester) async {
    await openEditor(tester, const Size(420, 800));
    await tester.tap(find.text('Add products'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Piece '));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Sale items'));
    await tester.pumpAndSettle();
    expect(find.text('Silver Fountain'), findsOneWidget);
    expect(find.textContaining('3 units'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
