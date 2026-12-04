import 'dart:async';

import '../../core/card.dart';
import '../exceptions.dart';
import '../models.dart';
import '../repositories.dart';

final class FakeAuthRepository implements AuthRepository {
  Profile? _profile;
  final _changes = StreamController<Profile?>.broadcast();

  @override
  Stream<Profile?> watchProfile() async* {
    yield _profile;
    yield* _changes.stream;
  }

  @override
  Future<void> signInWithGoogle() async {
    _profile = const Profile(
      id: 'me',
      displayName: 'Demo User',
      avatarUrl: null,
      role: Role.customer,
      isBanned: false,
    );
    _changes.add(_profile);
  }

  @override
  Future<void> signOut() async {
    _profile = null;
    _changes.add(_profile);
  }

  @override
  Future<void> updateDisplayName(String name) async {
    if (_profile == null) throw Exception('not signed in');
    _profile = Profile(
      id: _profile!.id,
      displayName: name.trim(),
      avatarUrl: _profile!.avatarUrl,
      role: _profile!.role,
      isBanned: _profile!.isBanned,
    );
    _changes.add(_profile);
  }
}

class FakeListingRepository implements ListingRepository {
  FakeListingRepository({List<Listing> seed = const []}) : _listings = [...seed];

  final List<Listing> _listings;

  @override
  Future<BrowseResult> browse({String? query, ListingCategory? category}) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final lower = (query ?? '').toLowerCase();
    final result = _listings
        .where((l) => l.status == ListingStatus.active)
        .where((l) => category == null || l.category == category)
        .where((l) => l.title.toLowerCase().contains(lower))
        .toList();
    return BrowseResult(listings: result, fromCache: false);
  }

  @override
  Future<Listing> getById(String id) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _listings.firstWhere((e) => e.id == id);
  }

  @override
  Future<List<Listing>> bySeller(String sellerId,
      {bool activeOnly = true}) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _listings
        .where((l) => l.sellerId == sellerId)
        .where((l) => !activeOnly || l.status == ListingStatus.active)
        .toList();
  }

  @override
  Future<List<Listing>> byIds(List<String> ids) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return ids
        .map((id) => _listings.firstWhere((e) => e.id == id,
            orElse: () => throw Exception('listing $id not found')))
        .toList();
  }

  @override
  Future<Listing> create(NewListing draft) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final l = Listing(
      id: 'l${_listings.length + 1}',
      sellerId: 'me',
      sellerName: 'Demo User',
      title: draft.title,
      description: draft.description,
      price: draft.price,
      category: draft.category,
      condition: draft.condition,
      imageUrl: draft.imagePath,
      status: ListingStatus.active,
      createdAt: DateTime.now(),
    );
    _listings.add(l);
    return l;
  }

  @override
  Future<void> remove(String id) async {
    _listings.removeWhere((l) => l.id == id);
  }

  @override
  Future<void> markViewed(Listing listing) async {}

  @override
  Future<List<Listing>> recentlyViewed() async => [];
}

class FakeCartRepository implements CartRepository {
  FakeCartRepository({Iterable<CartItem> seed = const []}) {
    for (final i in seed) {
      _items[i.listingId] = i;
    }
  }

  final _items = <String, CartItem>{};

  @override
  Future<List<CartItem>> items() async =>
      (_items.values.toList()..sort((a, b) => b.addedAt.compareTo(a.addedAt)));

  @override
  Future<void> add(Listing listing) async {
    _items.putIfAbsent(listing.id, () => CartItem(
          listingId: listing.id,
          sellerId: listing.sellerId,
          title: listing.title,
          price: listing.price,
          imageUrl: listing.imageUrl,
          addedAt: DateTime.now(),
        ));
  }

  @override
  Future<void> remove(String listingId) async {
    _items.remove(listingId);
  }

  @override
  Future<void> removeMany(List<String> listingIds) async {
    for (final id in listingIds) {
      _items.remove(id);
    }
  }

  @override
  Future<void> clear() async {
    _items.clear();
  }
}

final class FakeAddressRepository implements AddressRepository {
  final _items = <Address>[];

  @override
  Future<List<Address>> mine() async => List.from(_items);

  @override
  Future<Address> save(Address address) async {
    if (address.id == null) {
      final a = Address(
        label: address.label,
        recipientName: address.recipientName,
        phone: address.phone,
        street: address.street,
        city: address.city,
        postalCode: address.postalCode,
        isDefault: _items.isEmpty,
      );
      _items.add(a);
      return a;
    }
    final idx = _items.indexWhere((a) => a.id == address.id);
    if (idx >= 0) _items[idx] = address;
    return address;
  }

  @override
  Future<void> delete(String id) async {
    _items.removeWhere((a) => a.id == id);
  }

  @override
  Future<void> setDefault(String id) async {
    final target = _items.firstWhere((a) => a.id == id);
    final others = _items.where((a) => a.id != id).toList();
    _items
      ..clear()
      ..addAll(others.map((a) => Address(
            id: a.id,
            label: a.label,
            recipientName: a.recipientName,
            phone: a.phone,
            street: a.street,
            city: a.city,
            postalCode: a.postalCode,
            isDefault: false,
          )))
      ..add(Address(
        id: target.id,
        label: target.label,
        recipientName: target.recipientName,
        phone: target.phone,
        street: target.street,
        city: target.city,
        postalCode: target.postalCode,
        isDefault: true,
      ));
  }
}

final class FakeOrderRepository implements OrderRepository {
  final _orders = <Order>[];
  final _listingRepo = FakeListingRepository();

  @override
  Future<String> checkout({
    required List<String> listingIds,
    required String addressId,
    required CardInput card,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final listings = _listingRepo._listings
        .where((l) => listingIds.contains(l.id))
        .toList();
    if (listings.length != listingIds.length ||
        listings.any((l) => l.status != ListingStatus.active)) {
      throw ListingsUnavailableException();
    }
    final id = 'o${_orders.length + 1}';
    final items = listings.map((l) => OrderItem(
          id: 'oi${_orders.length + 1}',
          listingId: l.id,
          sellerId: l.sellerId,
          title: l.title,
          price: l.price,
          imageUrl: l.imageUrl,
          reviewed: false,
        )).toList();
    final total = listings.fold<double>(0, (a, b) => a + b.price);
    _orders.add(Order(
      id: id,
      buyerId: 'me',
      total: total,
      cardBrand: cardBrand(card.number),
      cardLast4: cardLast4(card.number),
      shipRecipientName: 'Demo',
      shipPhone: '000',
      shipStreet: '1 Main St',
      shipCity: 'City',
      shipPostalCode: '1000',
      createdAt: DateTime.now(),
      items: items,
    ));
    for (final l in listings) {
      l.status; // mark sold would be here
    }
    return id;
  }

  @override
  Future<List<Order>> mine() async => List.from(_orders);

  @override
  Future<Order> getById(String id) async =>
      _orders.firstWhere((o) => o.id == id);
}

class FakeReviewRepository implements ReviewRepository {
  @override
  Future<List<Review>> forSeller(String sellerId) async => [];

  @override
  Future<SellerRating> ratingFor(String sellerId) async =>
      const SellerRating(average: 0, count: 0);

  @override
  Future<void> submit({
    required String orderItemId,
    required String sellerId,
    required int rating,
    required String comment,
  }) async {}
}

final class FakeAdminRepository implements AdminRepository {
  @override
  Future<List<Listing>> allListings() async => [];

  @override
  Future<List<Order>> allOrders() async => [];

  @override
  Future<List<Profile>> allProfiles() async => [];

  @override
  Future<void> setBanned(String userId, bool banned) async {}
}