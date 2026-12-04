import 'package:flutter_test/flutter_test.dart';

import 'package:ecommerce_flutter/data/exceptions.dart';
import 'package:ecommerce_flutter/data/fake/fake_admin_repository.dart';
import 'package:ecommerce_flutter/data/fake/fake_auth_repository.dart';
import 'package:ecommerce_flutter/data/fake/fake_cart_repository.dart';
import 'package:ecommerce_flutter/data/fake/fake_listing_repository.dart';
import 'package:ecommerce_flutter/data/fake/fake_order_repository.dart';
import 'package:ecommerce_flutter/data/fake/mock_data.dart';
import 'package:ecommerce_flutter/data/models.dart';

const _card = CardInput(number: '4242 4242 4242 4242', expiry: '12/29', cvv: '123');

void main() {
  test('checkout rejects a non-Active listing and marks Active listings Sold',
      () async {
    final store = FakeStore();
    final listings = FakeListingRepository(store: store);
    final orders = FakeOrderRepository(store: store);

    await expectLater(
      orders.checkout(
        listingIds: const ['l1', 'l9'],
        addressId: 'addr1',
        card: _card,
      ),
      throwsA(isA<ListingsUnavailableException>()),
    );
    expect((await listings.getById('l1')).status, ListingStatus.active);
    expect((await listings.getById('l9')).status, ListingStatus.sold);

    await orders.checkout(
      listingIds: const ['l1', 'l3'],
      addressId: 'addr1',
      card: _card,
    );
    expect((await listings.getById('l1')).status, ListingStatus.sold);
    expect((await listings.getById('l3')).status, ListingStatus.sold);
    expect((await orders.mine()).first.items, hasLength(2));
  });

  test('browse filters text and category, Active only, newest first', () async {
    final store = FakeStore();
    store.listings
      ..clear()
      ..addAll([
        Listing(
          id: 'old_lamp', sellerId: 'seller_b', sellerName: 'Blair',
          title: 'Vintage lamp', description: 'Brass base', price: 20,
          category: Category.furniture, condition: Condition.good,
          status: ListingStatus.active, createdAt: DateTime.utc(2026, 1),
        ),
        Listing(
          id: 'new_lamp', sellerId: 'seller_b', sellerName: 'Blair',
          title: 'Desk LAMP', description: 'Adjustable', price: 25,
          category: Category.furniture, condition: Condition.likeNew,
          status: ListingStatus.active, createdAt: DateTime.utc(2026, 3),
        ),
        Listing(
          id: 'lamp_case', sellerId: 'seller_c', sellerName: 'Casey',
          title: 'Lamp case', description: 'Storage box', price: 8,
          category: Category.other, condition: Condition.fair,
          status: ListingStatus.active, createdAt: DateTime.utc(2026, 4),
        ),
        Listing(
          id: 'sold_lamp', sellerId: 'seller_b', sellerName: 'Blair',
          title: 'lamp sold', description: 'Already gone', price: 20,
          category: Category.furniture, condition: Condition.good,
          status: ListingStatus.sold, createdAt: DateTime.utc(2026, 5),
        ),
        Listing(
          id: 'phone', sellerId: 'seller_c', sellerName: 'Casey',
          title: 'Phone', description: 'Unlocked', price: 200,
          category: Category.electronics, condition: Condition.good,
          status: ListingStatus.active, createdAt: DateTime.utc(2026, 6),
        ),
      ]);
    final repo = FakeListingRepository(store: store);

    final all = await repo.browse();
    expect(all.fromCache, isFalse);
    expect(all.listings.map((l) => l.id),
        ['phone', 'lamp_case', 'new_lamp', 'old_lamp']);

    final lamps = await repo.browse(query: 'lamp', category: Category.furniture);
    expect(lamps.listings.map((l) => l.id), ['new_lamp', 'old_lamp']);

    final byText = await repo.browse(query: 'LAMP');
    expect(byText.listings.map((l) => l.id),
        ['lamp_case', 'new_lamp', 'old_lamp']);
  });

  test('cart add ignores duplicates', () async {
    final store = FakeStore();
    store.cartItems.clear();
    final cart = FakeCartRepository(store: store);
    final listing = store.listings.firstWhere((l) => l.id == 'l1');

    await cart.add(listing);
    await cart.add(Listing(
      id: listing.id,
      sellerId: listing.sellerId,
      sellerName: listing.sellerName,
      title: listing.title,
      description: listing.description,
      price: 999,
      category: listing.category,
      condition: listing.condition,
      status: listing.status,
      createdAt: listing.createdAt,
    ));

    final items = await cart.items();
    expect(items, hasLength(1));
    expect(items.single.listingId, 'l1');
    expect(items.single.price, 45);
  });

  test('updateDisplayName propagates to the store and a fresh sign-in', () async {
    final store = FakeStore();
    final auth = FakeAuthRepository(store: store);
    final admin = FakeAdminRepository(store: store);
    final emissions = <Profile?>[];
    final subscription = auth.watchProfile().listen(emissions.add);
    addTearDown(subscription.cancel);

    await auth.updateDisplayName('Alex Renamed');
    expect(store.me.displayName, 'Alex Renamed');
    expect(
      (await admin.allProfiles()).firstWhere((p) => p.id == 'me').displayName,
      'Alex Renamed',
    );

    await auth.signInWithGoogle();
    expect(emissions.last?.displayName, 'Alex Renamed');
  });
}
