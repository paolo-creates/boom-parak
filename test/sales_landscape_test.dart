import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:pos_2l/core/theme.dart';
import 'package:pos_2l/data/models.dart';
import 'package:pos_2l/screens/sales/sales_screen.dart';
import 'package:pos_2l/state/app_state.dart';

void main() {
  for (final size in [
    const Size(640, 320),
    const Size(840, 360),
    const Size(1024, 440)
  ]) {
    testWidgets('Sales scrolls in landscape at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final state = AppState();
      addTearDown(state.dispose);
      final sales = List.generate(
          40,
          (i) => SaleSummary(
                id: i + 1,
                subtotal: 100,
                discount: 5,
                discountLabel: 'Discount',
                total: 95,
                cash: 100,
                change: 5,
                method: 'cash',
                time: DateTime(2026, 12, 22, 12, i),
                items: 2,
              ));
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
            theme: buildTheme(dark: false),
            home: Scaffold(body: SalesScreen(loadSales: (_) async => sales))),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final scroll = find.byType(CustomScrollView);
      expect(scroll, findsOneWidget);
      await tester.drag(scroll, const Offset(0, -250));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('TX-1040'), 250,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('TX-1040'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('TX-1001'), 500,
          scrollable: find.byType(Scrollable).first);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.byType(TextField), -500,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byType(TextField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 160);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'TX-1002');
      await tester.pumpAndSettle();
      await tester.drag(scroll, const Offset(0, -220));
      await tester.pumpAndSettle();
      expect(find.byWidgetPredicate((w) => w is Text && w.data == 'TX-1002'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
