import 'dart:async';

import '../../core/card.dart';
import '../exceptions.dart';
import '../models.dart';
import '../repositories.dart';
import 'seed.dart';

class FakeAuthRepository implements AuthRepository {
  // In-memory only: accounts created in fake mode vanish when the app restarts.
  final _passwords = <String, String>{
    'demo@demo.com': 'demo1234',
    'admin@demo.com': 'admin1234',
  };
  final _profiles = <String, Profile>{
    'demo@demo.com': const Profile(
      id: 'u_demo',
      displayName: 'Demo Buyer',
      role: Role.customer,
      isBanned: false,
    ),
    'admin@demo.com': const Profile(
      id: 'u_admin',
      displayName: 'Admin',
      role: Role.admin,
      isBanned: false,
    ),
  };
  Profile? _profile;
  final _changes = StreamController<Profile?>.broadcast();

  Profile? get current => _profile;

  /// Everyone the admin screen can see (seeded sellers + registered accounts).
  List<Profile> get allProfiles => [...seedSellers, ..._profiles.values];

  void setBanned(String id, bool banned) {
    for (final e in _profiles.entries.toList()) {
      if (e.value.id == id) _profiles[e.key] = _copy(e.value, isBanned: banned);
    }
  }

  void _set(Profile? p) {
    _profile = p;
    _changes.add(p);
  }

  @override
  Stream<Profile?> watchProfile() async* {
    yield _profile;
    yield* _changes.stream;
  }

  @override
  Future<void> signInWithGoogle() async => _set(
    const Profile(
      id: 'me',
      displayName: 'Demo User',
      role: Role.customer,
      isBanned: false,
    ),
  );

  @override
  Future<void> signInWithEmail(String email, String password) async {
    final key = email.trim().toLowerCase();
    if (_passwords[key] != password)
      throw AuthFailedException('Invalid email or password');
    _set(_profiles[key]);
  }

  @override
  Future<void> signUpWithEmail(String email, String password) async {
    final key = email.trim().toLowerCase();
    if (_passwords.containsKey(key))
      throw AuthFailedException('An account with this email already exists');
    _passwords[key] = password;
    _profiles[key] = Profile(
      id: 'u_$key',
      displayName: key.split('@').first,
      role: Role.customer,
      isBanned: false,
    );
    _set(_profiles[key]);
  }

  @override
  Future<void> signOut() async => _set(null);

  @override
  Future<void> updateDisplayName(String name) async {
    final p = _profile;
    if (p == null) throw Exception('not signed in');
    final updated = _copy(p, displayName: name.trim());
    for (final e in _profiles.entries.toList()) {
      if (e.value.id == p.id) _profiles[e.key] = updated;
    }
    _set(updated);
  }

  static Profile _copy(Profile p, {String? displayName, bool? isBanned}) =>
      Profile(
        id: p.id,
        displayName: displayName ?? p.displayName,
        avatarUrl: p.avatarUrl,
        role: p.role,
        isBanned: isBanned ?? p.isBanned,
      );
}

Listing _withStatus(Listing l, ListingStatus s) => Listing(
  id: l.id,
  sellerId: l.sellerId,
  sellerName: l.sellerName,
  sellerAvatarUrl: l.sellerAvatarUrl,
  title: l.title,
  description: l.description,
  price: l.price,
  category: l.category,
  condition: l.condition,
  imageUrl: l.imageUrl,
  status: s,
  createdAt: l.createdAt,
);

class FakeListingRepository implements ListingRepository {
  FakeListingRepository({List<Listing> seed = const [], this.currentUser})
    : _listings = [...seed];

  final List<Listing> _listings;
  final _viewed = <String>[];

  /// Who is "signed in", so new listings get the right seller.
  final Profile? Function()? currentUser;

  List<Listing> get all => List.unmodifiable(_listings);

  void markSold(Iterable<String> ids) {
    for (var i = 0; i < _listings.length; i++) {
      if (ids.contains(_listings[i].id)) {
        _listings[i] = _withStatus(_listings[i], ListingStatus.sold);
      }
    }
  }

  static int _newestFirst(Listing a, Listing b) =>
      b.createdAt.compareTo(a.createdAt);

  @override
  Future<BrowseResult> browse({
    String? query,
    ListingCategory? category,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final lower = (query ?? '').toLowerCase();
    final result =
        _listings
            .where((l) => l.status == ListingStatus.active)
            .where((l) => category == null || l.category == category)
            .where((l) => l.title.toLowerCase().contains(lower))
            .toList()
          ..sort(_newestFirst);
    return BrowseResult(listings: result, fromCache: false);
  }

  @override
  Future<Listing> getById(String id) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _listings.firstWhere((e) => e.id == id);
  }

  @override
  Future<List<Listing>> bySeller(
    String sellerId, {
    bool activeOnly = true,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _listings
        .where((l) => l.sellerId == sellerId)
        .where((l) => !activeOnly || l.status == ListingStatus.active)
        .toList()
      ..sort(_newestFirst);
  }

  @override
  Future<List<Listing>> byIds(List<String> ids) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return ids
        .map(
          (id) => _listings.firstWhere(
            (e) => e.id == id,
            orElse: () => throw Exception('listing $id not found'),
          ),
        )
        .toList();
  }

  @override
  Future<Listing> create(NewListing draft) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final me = currentUser?.call();
    final l = Listing(
      id: 'l${_listings.length + 1}',
      sellerId: me?.id ?? 'me',
      sellerName: me?.displayName ?? 'Demo User',
      title: draft.title,
      description: draft.description,
      price: draft.price,
      category: draft.category,
      condition: draft.condition,
      // The picked photo is a local file path, which Image.network can't load.
      imageUrl:
          'https://placehold.co/600x600/png?text=${Uri.encodeQueryComponent(draft.title)}',
      status: ListingStatus.active,
      createdAt: DateTime.now(),
    );
    _listings.add(l);
    return l;
  }

  @override
  Future<void> remove(String id) async {
    for (var i = 0; i < _listings.length; i++) {
      if (_listings[i].id == id)
        _listings[i] = _withStatus(_listings[i], ListingStatus.removed);
    }
  }

  @override
  Future<void> markViewed(Listing listing) async {
    _viewed
      ..remove(listing.id)
      ..insert(0, listing.id);
  }

  @override
  Future<List<Listing>> recentlyViewed() async => [
    for (final id in _viewed.take(10))
      ..._listings.where((l) => l.id == id && l.status == ListingStatus.active),
  ];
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
    _items.putIfAbsent(
      listing.id,
      () => CartItem(
        listingId: listing.id,
        sellerId: listing.sellerId,
        title: listing.title,
        price: listing.price,
        imageUrl: listing.imageUrl,
        addedAt: DateTime.now(),
      ),
    );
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

class FakeAddressRepository implements AddressRepository {
  final _items = <Address>[];

  @override
  Future<List<Address>> mine() async => List.from(_items);

  Address _with(Address a, {String? id, bool? isDefault}) => Address(
    id: id ?? a.id,
    label: a.label,
    recipientName: a.recipientName,
    phone: a.phone,
    street: a.street,
    city: a.city,
    postalCode: a.postalCode,
    isDefault: isDefault ?? a.isDefault,
  );

  @override
  Future<Address> save(Address address) async {
    if (address.id == null) {
      final a = _with(
        address,
        id: 'a${DateTime.now().microsecondsSinceEpoch}',
        isDefault: _items.isEmpty,
      );
      _items.add(a);
      return a;
    }
    final idx = _items.indexWhere((a) => a.id == address.id);
    if (idx >= 0)
      _items[idx] = _with(address, isDefault: _items[idx].isDefault);
    return _items[idx];
  }

  @override
  Future<void> delete(String id) async => _items.removeWhere((a) => a.id == id);

  @override
  Future<void> setDefault(String id) async {
    for (var i = 0; i < _items.length; i++) {
      _items[i] = _with(_items[i], isDefault: _items[i].id == id);
    }
  }
}

class FakeOrderRepository implements OrderRepository {
  FakeOrderRepository({
    required this.listings,
    required this.addresses,
    this.currentUser,
  });

  final FakeListingRepository listings;
  final FakeAddressRepository addresses;
  final Profile? Function()? currentUser;
  final _orders = <Order>[];

  List<Order> get all => List.unmodifiable(_orders);

  @override
  Future<String> checkout({
    required List<String> listingIds,
    required String addressId,
    required CardInput card,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final found = listings.all.where((l) => listingIds.contains(l.id)).toList();
    if (found.length != listingIds.length ||
        found.any((l) => l.status != ListingStatus.active)) {
      throw ListingsUnavailableException();
    }
    final addr = (await addresses.mine()).firstWhere(
      (a) => a.id == addressId,
      orElse: () => throw NoAddressException(),
    );
    final id = 'o${_orders.length + 1}';
    _orders.add(
      Order(
        id: id,
        buyerId: currentUser?.call()?.id ?? 'me',
        total: found.fold<double>(0, (a, b) => a + b.price),
        cardBrand: cardBrand(card.number),
        cardLast4: cardLast4(card.number),
        shipRecipientName: addr.recipientName,
        shipPhone: addr.phone,
        shipStreet: addr.street,
        shipCity: addr.city,
        shipPostalCode: addr.postalCode,
        createdAt: DateTime.now(),
        items: [
          for (final l in found)
            OrderItem(
              id: '$id-${l.id}',
              listingId: l.id,
              sellerId: l.sellerId,
              title: l.title,
              price: l.price,
              imageUrl: l.imageUrl,
              reviewed: false,
            ),
        ],
      ),
    );
    listings.markSold(listingIds);
    return id;
  }

  @override
  Future<List<Order>> mine() async {
    final me = currentUser?.call()?.id ?? 'me';
    return _orders.where((o) => o.buyerId == me).toList().reversed.toList();
  }

  @override
  Future<Order> getById(String id) async =>
      _orders.firstWhere((o) => o.id == id);
}

class FakeReviewRepository implements ReviewRepository {
  FakeReviewRepository({List<Review> seed = const []}) : _reviews = [...seed];

  final List<Review> _reviews;

  @override
  Future<List<Review>> forSeller(String sellerId) async =>
      _reviews.where((r) => r.sellerId == sellerId).toList();

  @override
  Future<SellerRating> ratingFor(String sellerId) async {
    final rs = await forSeller(sellerId);
    if (rs.isEmpty) return const SellerRating(average: 0, count: 0);
    return SellerRating(
      average: rs.fold<int>(0, (a, r) => a + r.rating) / rs.length,
      count: rs.length,
    );
  }

  @override
  Future<void> submit({
    required String orderItemId,
    required String sellerId,
    required int rating,
    required String comment,
  }) async {
    _reviews.add(
      Review(
        id: 'r${_reviews.length + 100}',
        sellerId: sellerId,
        reviewerName: 'You',
        rating: rating,
        comment: comment,
        createdAt: DateTime.now(),
      ),
    );
  }
}

class FakeAdminRepository implements AdminRepository {
  FakeAdminRepository({
    required this.auth,
    required this.listings,
    required this.orders,
  });

  final FakeAuthRepository auth;
  final FakeListingRepository listings;
  final FakeOrderRepository orders;

  @override
  Future<List<Listing>> allListings() async => listings.all.toList();

  @override
  Future<List<Order>> allOrders() async => orders.all.toList();

  @override
  Future<List<Profile>> allProfiles() async => auth.allProfiles;

  @override
  Future<void> setBanned(String userId, bool banned) async =>
      auth.setBanned(userId, banned);
}
