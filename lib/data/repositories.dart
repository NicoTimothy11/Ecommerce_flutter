import 'models.dart';

abstract class AuthRepository {
  /// null = signed out. Re-reads the Profile each time it is listened to.
  Stream<Profile?> watchProfile();
  Future<void> signInWithGoogle();
  Future<void> signInWithEmail(String email, String password);

  /// Creates the account and signs in; throws [AuthFailedException] on failure.
  Future<void> signUpWithEmail(String email, String password);
  Future<void> signOut();
  Future<void> updateDisplayName(String name);
}

abstract class ListingRepository {
  Future<BrowseResult> browse({String? query, ListingCategory? category});
  Future<Listing> getById(String id);
  Future<List<Listing>> bySeller(String sellerId, {bool activeOnly = true});
  Future<List<Listing>> byIds(List<String> ids);
  Future<Listing> create(NewListing draft);
  Future<void> remove(String id);
  Future<void> markViewed(Listing listing);
  Future<List<Listing>> recentlyViewed();
}

abstract class CartRepository {
  Future<List<CartItem>> items();
  Future<void> add(Listing listing);
  Future<void> remove(String listingId);
  Future<void> removeMany(List<String> listingIds);
  Future<void> clear();
}

abstract class AddressRepository {
  Future<List<Address>> mine();
  Future<Address> save(Address address);
  Future<void> delete(String id);
  Future<void> setDefault(String id);
}

abstract class OrderRepository {
  Future<String> checkout({
    required List<String> listingIds,
    required String addressId,
    required CardInput card,
  });
  Future<List<Order>> mine();
  Future<Order> getById(String id);
}

abstract class ReviewRepository {
  Future<List<Review>> forSeller(String sellerId);
  Future<SellerRating> ratingFor(String sellerId);
  Future<void> submit({
    required String orderItemId,
    required String sellerId,
    required int rating,
    required String comment,
  });
}

abstract class AdminRepository {
  Future<List<Listing>> allListings();
  Future<List<Order>> allOrders();
  Future<List<Profile>> allProfiles();
  Future<void> setBanned(String userId, bool banned);
}
