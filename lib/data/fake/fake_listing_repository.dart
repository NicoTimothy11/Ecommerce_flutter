import '../exceptions.dart';
import '../models.dart';
import '../repositories.dart';
import 'mock_data.dart';

class FakeListingRepository implements ListingRepository {
  FakeListingRepository({FakeStore? store})
      : _store = store ?? fakeStore,
        _listings = (store ?? fakeStore).listings;

  final FakeStore _store;
  final List<Listing> _listings;
  final List<Listing> _recent = [];

  @override
  Future<BrowseResult> browse({String? query, Category? category}) async {
    await Future.delayed(fakeDelay);
    final text = query?.trim().toLowerCase() ?? '';
    final matches = _listings
        .where((l) =>
            l.status == ListingStatus.active &&
            (category == null || l.category == category) &&
            (text.isEmpty ||
                l.title.toLowerCase().contains(text) ||
                l.description.toLowerCase().contains(text)))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return BrowseResult(listings: matches.take(50).toList(), fromCache: false);
  }

  @override
  Future<Listing> getById(String id) async {
    await Future.delayed(fakeDelay);
    return _listings.firstWhere((l) => l.id == id);
  }

  @override
  Future<List<Listing>> bySeller(String sellerId, {bool activeOnly = true}) async {
    await Future.delayed(fakeDelay);
    final matches = _listings
        .where((l) =>
            l.sellerId == sellerId &&
            (!activeOnly || l.status == ListingStatus.active))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return matches;
  }

  @override
  Future<List<Listing>> byIds(List<String> ids) async {
    await Future.delayed(fakeDelay);
    return _listings.where((l) => ids.contains(l.id)).toList();
  }

  @override
  Future<Listing> create(NewListing draft) async {
    await Future.delayed(fakeDelay);
    final me = _store.me;
    if (me.isBanned) throw BannedException();
    final listing = Listing(
      id: 'l${DateTime.now().microsecondsSinceEpoch}',
      sellerId: me.id,
      sellerName: me.displayName,
      sellerAvatarUrl: me.avatarUrl,
      title: draft.title,
      description: draft.description,
      price: draft.price,
      category: draft.category,
      condition: draft.condition,
      status: ListingStatus.active,
      createdAt: DateTime.now(),
    );
    _listings.add(listing);
    return listing;
  }

  @override
  Future<void> remove(String id) async {
    await Future.delayed(fakeDelay);
    final index = _listings.indexWhere((l) => l.id == id);
    if (index < 0) return;
    final me = _store.me;
    final listing = _listings[index];
    if (listing.sellerId != me.id && me.role != Role.admin) return;
    _listings[index] = listingWithStatus(listing, ListingStatus.removed);
  }

  @override
  Future<void> markViewed(Listing listing) async {
    await Future.delayed(fakeDelay);
    _recent.removeWhere((l) => l.id == listing.id);
    _recent.insert(0, listing);
    if (_recent.length > 10) _recent.removeRange(10, _recent.length);
  }

  @override
  Future<List<Listing>> recentlyViewed() async {
    await Future.delayed(fakeDelay);
    return List<Listing>.of(_recent);
  }
}

Listing listingWithStatus(Listing listing, ListingStatus status) => Listing(
      id: listing.id,
      sellerId: listing.sellerId,
      sellerName: listing.sellerName,
      sellerAvatarUrl: listing.sellerAvatarUrl,
      title: listing.title,
      description: listing.description,
      price: listing.price,
      category: listing.category,
      condition: listing.condition,
      imageUrl: listing.imageUrl,
      status: status,
      createdAt: listing.createdAt,
    );
