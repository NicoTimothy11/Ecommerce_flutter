// Temporary BE placeholders: the FAKE switch names these classes but their real
// Supabase/SQLite implementations do not exist in this checkout yet.
// BE: replace this file with the real repositories.
import '../models.dart';
import '../repositories.dart';

class SupabaseAuthRepository implements AuthRepository {
  @override
  Stream<Profile?> watchProfile() => throw UnimplementedError();

  @override
  Future<void> signInWithGoogle() => throw UnimplementedError();

  @override
  Future<void> signOut() => throw UnimplementedError();

  @override
  Future<void> updateDisplayName(String name) => throw UnimplementedError();
}

class SupabaseListingRepository implements ListingRepository {
  @override
  Future<BrowseResult> browse({String? query, Category? category}) =>
      throw UnimplementedError();

  @override
  Future<Listing> getById(String id) => throw UnimplementedError();

  @override
  Future<List<Listing>> bySeller(String sellerId, {bool activeOnly = true}) =>
      throw UnimplementedError();

  @override
  Future<List<Listing>> byIds(List<String> ids) => throw UnimplementedError();

  @override
  Future<Listing> create(NewListing draft) => throw UnimplementedError();

  @override
  Future<void> remove(String id) => throw UnimplementedError();

  @override
  Future<void> markViewed(Listing listing) => throw UnimplementedError();

  @override
  Future<List<Listing>> recentlyViewed() => throw UnimplementedError();
}

class SqliteCartRepository implements CartRepository {
  @override
  Future<List<CartItem>> items() => throw UnimplementedError();

  @override
  Future<void> add(Listing listing) => throw UnimplementedError();

  @override
  Future<void> remove(String listingId) => throw UnimplementedError();

  @override
  Future<void> removeMany(List<String> listingIds) => throw UnimplementedError();

  @override
  Future<void> clear() => throw UnimplementedError();
}

class SupabaseAddressRepository implements AddressRepository {
  @override
  Future<List<Address>> mine() => throw UnimplementedError();

  @override
  Future<Address> save(Address address) => throw UnimplementedError();

  @override
  Future<void> delete(String id) => throw UnimplementedError();

  @override
  Future<void> setDefault(String id) => throw UnimplementedError();
}

class SupabaseOrderRepository implements OrderRepository {
  @override
  Future<String> checkout({
    required List<String> listingIds,
    required String addressId,
    required CardInput card,
  }) => throw UnimplementedError();

  @override
  Future<List<Order>> mine() => throw UnimplementedError();

  @override
  Future<Order> getById(String id) => throw UnimplementedError();
}

class SupabaseReviewRepository implements ReviewRepository {
  @override
  Future<List<Review>> forSeller(String sellerId) => throw UnimplementedError();

  @override
  Future<SellerRating> ratingFor(String sellerId) => throw UnimplementedError();

  @override
  Future<void> submit({
    required String orderItemId,
    required String sellerId,
    required int rating,
    required String comment,
  }) => throw UnimplementedError();
}

class SupabaseAdminRepository implements AdminRepository {
  @override
  Future<List<Listing>> allListings() => throw UnimplementedError();

  @override
  Future<List<Order>> allOrders() => throw UnimplementedError();

  @override
  Future<List<Profile>> allProfiles() => throw UnimplementedError();

  @override
  Future<void> setBanned(String userId, bool banned) => throw UnimplementedError();
}
