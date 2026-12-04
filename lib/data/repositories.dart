import 'models.dart';

abstract class AuthRepository {
  /// Emits null when signed out, the Profile when signed in, and again after the Profile changes.
  Stream<Profile?> watchProfile();

  Future<void> signInWithGoogle(); // opens the browser; result arrives via watchProfile

  Future<void> signOut(); // also clears the local Cart

  Future<void> updateDisplayName(String name);
}

abstract class ListingRepository {
  /// Active Listings, newest first, max 50. Falls back to the SQLite cache when offline.
  Future<BrowseResult> browse({String? query, Category? category});

  Future<Listing> getById(String id); // any status

  Future<List<Listing>> bySeller(String sellerId, {bool activeOnly = true});

  Future<List<Listing>> byIds(List<String> ids); // used by the Cart to check status

  Future<Listing> create(NewListing draft); // uploads the photo first

  Future<void> remove(String id); // Active -> Removed (own, or any if Admin)

  Future<void> markViewed(Listing listing); // SQLite

  Future<List<Listing>> recentlyViewed(); // SQLite, newest first, max 10
}

abstract class CartRepository {
  // SQLite only
  Future<List<CartItem>> items();

  Future<void> add(Listing listing); // ignores duplicates

  Future<void> remove(String listingId);

  Future<void> removeMany(List<String> listingIds);

  Future<void> clear();
}

abstract class AddressRepository {
  Future<List<Address>> mine(); // default first

  Future<Address> save(Address address); // insert when id == null, else update

  Future<void> delete(String id);

  Future<void> setDefault(String id);
}

abstract class OrderRepository {
  /// Throws ListingsUnavailableException / BannedException / NoAddressException.
  /// Checks the card format before calling the server (throws ArgumentError if invalid).
  Future<String> checkout({
    required List<String> listingIds,
    required String addressId,
    required CardInput card,
  });

  Future<List<Order>> mine(); // newest first

  Future<Order> getById(String id);
}

abstract class ReviewRepository {
  Future<List<Review>> forSeller(String sellerId); // newest first

  Future<SellerRating> ratingFor(String sellerId);

  Future<void> submit({
    required String orderItemId,
    required String sellerId,
    required int rating,
    required String comment,
  });
}

abstract class AdminRepository {
  Future<List<Listing>> allListings(); // every status, newest first

  Future<List<Order>> allOrders(); // newest first

  Future<List<Profile>> allProfiles();

  Future<void> setBanned(String userId, bool banned);
}
