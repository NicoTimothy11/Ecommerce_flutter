import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ecommerce_flutter/features/checkout/checkout_screen.dart';

void main() {
  // Regression: checkout used to throw on open (GoRouterState.of in initState).
  testWidgets('opens and shows the order summary', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: CheckoutScreen(listingIds: ['l1'])),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Place order'), findsOneWidget);
    expect(find.text('iPhone 12 64GB'), findsOneWidget);
    expect(find.text('Add an address'), findsOneWidget);
  });

  testWidgets('expiry gets its slash automatically', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: CheckoutScreen(listingIds: ['l1'])),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Expiry'),
      '1230',
    );
    expect(find.text('12/30'), findsOneWidget);
  });
}
