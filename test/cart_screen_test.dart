import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ecommerce_flutter/data/fake/fake_cart_repository.dart';
import 'package:ecommerce_flutter/data/fake/fake_listing_repository.dart';
import 'package:ecommerce_flutter/data/fake/mock_data.dart';
import 'package:ecommerce_flutter/data/models.dart';
import 'package:ecommerce_flutter/data/providers.dart';
import 'package:ecommerce_flutter/features/cart/cart_screen.dart';

class _Harness {
  _Harness({
    required this.store,
    required this.listingRepo,
    required this.cartRepo,
    required this.router,
  });

  final FakeStore store;
  final FakeListingRepository listingRepo;
  final FakeCartRepository cartRepo;
  final GoRouter router;

  Widget build() => MaterialApp.router(routerConfig: router);
}

_Harness _buildHarness({
  required List<CartItem> cartItems,
  bool listingRepoThrows = false,
}) {
  final store = FakeStore();
  store.cartItems
    ..clear()
    ..addAll(cartItems);

  FakeListingRepository listingRepo;
  if (listingRepoThrows) {
    listingRepo = _ThrowingListingRepo(store: store);
  } else {
    listingRepo = FakeListingRepository(store: store);
  }
  final cartRepo = FakeCartRepository(store: store);

  late final GoRouter router;
  router = GoRouter(
    initialLocation: '/cart',
    routes: [
      GoRoute(
        path: '/cart',
        builder: (_, _) => ProviderScope(
          overrides: [
            listingRepoProvider.overrideWithValue(listingRepo),
            cartRepoProvider.overrideWithValue(cartRepo),
          ],
          child: const CartScreen(),
        ),
      ),
      GoRoute(
        path: '/checkout',
        builder: (context, state) => Text('checkout: ${state.extra}'),
      ),
    ],
  );

  return _Harness(
    store: store,
    listingRepo: listingRepo,
    cartRepo: cartRepo,
    router: router,
  );
}

class _ThrowingListingRepo extends FakeListingRepository {
  _ThrowingListingRepo({required FakeStore store}) : super(store: store);

  @override
  Future<List<Listing>> byIds(List<String> ids) async {
    debugPrint('THROWING byIds called with $ids');
    await super.byIds(ids);
    throw Exception('offline');
  }
}

Future<void> _pumpCart(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(harness.build());
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

final _cartItems = [
  CartItem(
    listingId: 'l1',
    sellerId: 'seller_b',
    title: 'Wireless headphones',
    price: 45,
    addedAt: DateTime.utc(2026, 11, 30, 10),
  ),
  CartItem(
    listingId: 'l9',
    sellerId: 'seller_c',
    title: 'Running shoes',
    price: 28,
    addedAt: DateTime.utc(2026, 11, 30, 11),
  ),
  CartItem(
    listingId: 'l10',
    sellerId: 'seller_b',
    title: 'Novel collection',
    price: 9,
    addedAt: DateTime.utc(2026, 11, 30, 12),
  ),
];
// l1 is Active; l9 is sold; l10 is removed (see mock_data).

void main() {
  testWidgets('shows a spinner while loading', (tester) async {
    final harness = _buildHarness(cartItems: _cartItems);
    await tester.pumpWidget(harness.build());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await _pumpCart(tester, harness);
  });

  testWidgets(
    'lists items, totals Active items only, checks out with Active ids',
    (tester) async {
      final harness = _buildHarness(cartItems: _cartItems);
      await _pumpCart(tester, harness);

      expect(find.text('Wireless headphones'), findsOneWidget);
      expect(find.text('\$45.00'), findsOneWidget);
      expect(find.text('Running shoes'), findsOneWidget);
      expect(find.text('Novel collection'), findsOneWidget);
      // Non-Active items are labelled and excluded from the total.
      expect(find.text('No longer available'), findsNWidgets(2));
      expect(find.text('Total: \$45.00'), findsOneWidget);

      await tester.tap(find.text('Checkout'));
      await tester.pumpAndSettle();
      expect(find.text('checkout: [l1]'), findsOneWidget);
    },
  );

  testWidgets('remove deletes the row and refreshes the total', (tester) async {
    final harness = _buildHarness(cartItems: _cartItems);
    await _pumpCart(tester, harness);

    // Items are newest first: l10, l9, l1. Remove the first row (l10).
    await tester.tap(find.byIcon(Icons.delete).first);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Novel collection'), findsNothing);
    expect(find.text('No longer available'), findsOneWidget);
    expect(find.text('Total: \$45.00'), findsOneWidget);
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    expect(find.text('checkout: [l1]'), findsOneWidget);
  });

  testWidgets('disables Checkout when nothing is Active', (tester) async {
    final harness = _buildHarness(
      cartItems: [
        CartItem(
          listingId: 'l9',
          sellerId: 'seller_c',
          title: 'Running shoes',
          price: 28,
          addedAt: DateTime.utc(2026, 11, 30, 11),
        ),
      ],
    );
    await _pumpCart(tester, harness);

    expect(find.text('Total: \$0.00'), findsOneWidget);
    final checkout = find.byWidgetPredicate(
      (widget) =>
          widget is FilledButton && (widget.child as Text?)?.data == 'Checkout',
    );
    expect(tester.widget<FilledButton>(checkout).onPressed, isNull);
  });

  testWidgets('shows items without status checks when the status call fails', (
    tester,
  ) async {
    final harness = _buildHarness(
      cartItems: _cartItems,
      listingRepoThrows: true,
    );
    await _pumpCart(tester, harness);

    expect(find.text('No longer available'), findsNothing);
    expect(find.text('Total: \$82.00'), findsOneWidget);
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    expect(find.text('checkout: [l10, l9, l1]'), findsOneWidget);
  });

  testWidgets('shows an empty message', (tester) async {
    final harness = _buildHarness(cartItems: const []);
    await _pumpCart(tester, harness);

    expect(find.text('Your cart is empty'), findsOneWidget);
    expect(find.byIcon(Icons.delete), findsNothing);
  });
}
