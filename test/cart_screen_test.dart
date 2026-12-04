import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ecommerce_flutter/data/fake/fakes.dart';
import 'package:ecommerce_flutter/data/models.dart';
import 'package:ecommerce_flutter/data/providers.dart';
import 'package:ecommerce_flutter/features/cart/cart_screen.dart';

class _Harness {
  _Harness({
    required this.listingRepo,
    required this.cartRepo,
    required this.router,
  });

  final FakeListingRepository listingRepo;
  final FakeCartRepository cartRepo;
  final GoRouter router;

  Widget build() => MaterialApp.router(routerConfig: router);
}

_Harness _buildHarness({
  required List<CartItem> cartItems,
  bool listingRepoThrows = false,
}) {
  FakeListingRepository listingRepo;
  if (listingRepoThrows) {
    listingRepo = _ThrowingListingRepo();
  } else {
    listingRepo = FakeListingRepository(seed: _listings);
  }
  final cartRepo = FakeCartRepository(seed: cartItems);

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
    listingRepo: listingRepo,
    cartRepo: cartRepo,
    router: router,
  );
}

class _ThrowingListingRepo extends FakeListingRepository {
  _ThrowingListingRepo() : super(seed: _listings);

  @override
  Future<List<Listing>> byIds(List<String> ids) async {
    throw Exception('offline');
  }
}

Future<void> _pumpCart(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(harness.build());
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

Listing _l(String id, ListingStatus s) => Listing(
      id: id,
      sellerId: 'seller_b',
      sellerName: 'Blair',
      title: id,
      description: '',
      price: 1,
      category: ListingCategory.other,
      condition: Condition.good,
      status: s,
      createdAt: DateTime.utc(2026, 11, 1),
    );

final _listings = [
  _l('l1', ListingStatus.active),
  _l('l9', ListingStatus.sold),
  _l('l10', ListingStatus.removed),
];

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
// l1 is Active; l9 is sold; l10 is removed (see _listings).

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
