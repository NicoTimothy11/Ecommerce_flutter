import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ecommerce_flutter/data/fake/fake_auth_repository.dart';
import 'package:ecommerce_flutter/data/fake/fake_cart_repository.dart';
import 'package:ecommerce_flutter/data/fake/fake_listing_repository.dart';
import 'package:ecommerce_flutter/data/fake/fake_review_repository.dart';
import 'package:ecommerce_flutter/data/fake/mock_data.dart';
import 'package:ecommerce_flutter/data/models.dart';
import 'package:ecommerce_flutter/data/providers.dart';
import 'package:ecommerce_flutter/features/listing/listing_detail_screen.dart';

Listing _listing({
  String sellerId = 'seller_b',
  ListingStatus status = ListingStatus.active,
}) =>
    Listing(
      id: 'l1',
      sellerId: sellerId,
      sellerName: 'Blair',
      title: 'Wireless headphones',
      description: 'Over-ear, barely used',
      price: 45,
      category: Category.electronics,
      condition: Condition.likeNew,
      status: status,
      createdAt: DateTime.utc(2026, 12, 1),
    );

class _CountingListingRepo extends FakeListingRepository {
  _CountingListingRepo(FakeStore store) : super(store: store);

  int viewedCalls = 0;

  @override
  Future<void> markViewed(Listing listing) async {
    viewedCalls++;
    await super.markViewed(listing);
  }
}

class _Harness {
  _Harness({required Listing listing, bool inCart = false}) {
    store = FakeStore();
    store.listings
      ..clear()
      ..add(listing);
    store.cartItems.clear();
    if (inCart) {
      store.cartItems.add(CartItem(
        listingId: listing.id,
        sellerId: listing.sellerId,
        title: listing.title,
        price: listing.price,
        addedAt: DateTime.utc(2026, 12, 2),
      ));
    }
    listingRepo = _CountingListingRepo(store);
    cartRepo = FakeCartRepository(store: store);
    router = GoRouter(
      initialLocation: '/listing/${listing.id}',
      routes: [
        GoRoute(
          path: '/listing/:id',
          builder: (_, _) => ProviderScope(
            overrides: [
              listingRepoProvider.overrideWithValue(listingRepo),
              cartRepoProvider.overrideWithValue(cartRepo),
              authRepoProvider.overrideWithValue(FakeAuthRepository(store: store)),
              reviewRepoProvider.overrideWithValue(FakeReviewRepository(store: store)),
            ],
            child: const ListingDetailScreen(),
          ),
        ),
        GoRoute(path: '/cart', builder: (_, _) => const Text('cart page')),
        GoRoute(path: '/seller/:id', builder: (_, _) => const Text('seller page')),
      ],
    );
  }

  late final FakeStore store;
  late final _CountingListingRepo listingRepo;
  late final FakeCartRepository cartRepo;
  late final GoRouter router;

  Widget build() => MaterialApp.router(routerConfig: router);
}

Future<void> _pumpDetail(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(harness.build());
  // The shared fakes resolving their values use a 300 ms delay; the body's
  // providers start only once the listing itself has loaded.
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('own listing shows no action button', (tester) async {
    final harness = _Harness(listing: _listing(sellerId: 'me'));
    await _pumpDetail(tester, harness);

    expect(find.text('This is your listing'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('sold listing shows a disabled button', (tester) async {
    final harness = _Harness(listing: _listing(status: ListingStatus.sold));
    await _pumpDetail(tester, harness);

    expect(find.text('No longer available'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
  });

  testWidgets('listing in cart opens the cart', (tester) async {
    final harness = _Harness(listing: _listing(), inCart: true);
    await _pumpDetail(tester, harness);

    expect(find.text('In cart'), findsOneWidget);
    await tester.tap(find.text('In cart'));
    await tester.pumpAndSettle();

    expect(find.text('cart page'), findsOneWidget);
  });

  testWidgets('addable listing shows its details, rating and marks viewed once',
      (tester) async {
    final harness = _Harness(listing: _listing());
    await _pumpDetail(tester, harness);

    expect(find.text('Wireless headphones'), findsOneWidget);
    expect(find.text('\$45.00'), findsOneWidget);
    expect(find.text('Condition: likeNew'), findsOneWidget);
    expect(find.text('Category: electronics'), findsOneWidget);
    expect(find.text('Over-ear, barely used'), findsOneWidget);
    expect(find.text('★ 4.5 (2)'), findsOneWidget);
    expect(harness.listingRepo.viewedCalls, 1);

    await tester.tap(find.text('Blair'));
    await tester.pumpAndSettle();
    expect(find.text('seller page'), findsOneWidget);
  });

  testWidgets('Add to cart confirms and invalidates the cart', (tester) async {
    final harness = _Harness(listing: _listing());
    await _pumpDetail(tester, harness);

    await tester.tap(find.text('Add to cart'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Added to cart'), findsOneWidget);
    expect(find.text('In cart'), findsOneWidget);
  });
}
