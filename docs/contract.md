# Shared contract (Backend ⇄ Frontend)

The full, copy-paste versions of these files are in [plan-backend.md](plan-backend.md) §0. Agree on this in **hour 1 of day 1** and commit it before splitting up. Don't change it without telling the other person. Anything not in this file belongs to one side only.

## Packages (`pubspec.yaml`)
```yaml
dependencies:
  flutter_riverpod: ^2.5.0
  go_router: ^14.0.0
  supabase_flutter: ^2.5.0
  sqflite: ^2.3.0
  path: ^1.9.0
  image_picker: ^1.1.0
dev_dependencies:
  flutter_test:
    sdk: flutter
```
(Use the latest versions `flutter pub add` picks. These numbers are minimums.)

## Folder layout and who owns it
```
lib/
  main.dart                    BE (pasted from plan-backend §10)
  app.dart                     FE  the App widget (MaterialApp.router)
  router.dart                  FE
  core/
    card.dart                  BE  card format checks + brand (with test)
    format.dart                FE  money/date formatting, currency symbol
  data/
    models.dart                BOTH (hour 1), then BE maintains
    repositories.dart          BOTH (hour 1) — abstract interfaces below
    exceptions.dart            BOTH (hour 1)
    providers.dart             FE writes a fakes-only version first; BE replaces it with the FAKE switch (plan-backend §18)
    fake/fakes.dart            FE  in-memory fakes, class names exactly as in the switch below
    supabase/                  BE  real implementations
    local/db.dart              BE  sqflite open + schema
    local/cart_repository.dart BE
  features/<feature>/...       FE  screens, widgets, controllers
test/
  card_test.dart               BE
```

## The FAKE switch (`lib/data/providers.dart`)
```dart
const useFakes = bool.fromEnvironment('FAKE', defaultValue: true);

final authRepoProvider    = Provider<AuthRepository>((ref)    => useFakes ? FakeAuthRepository()    : SupabaseAuthRepository());
final listingRepoProvider = Provider<ListingRepository>((ref) => useFakes ? FakeListingRepository() : SupabaseListingRepository());
final cartRepoProvider    = Provider<CartRepository>((ref)    => useFakes ? FakeCartRepository()    : SqliteCartRepository());
final addressRepoProvider = Provider<AddressRepository>((ref) => useFakes ? FakeAddressRepository() : SupabaseAddressRepository());
final orderRepoProvider   = Provider<OrderRepository>((ref)   => useFakes ? FakeOrderRepository()   : SupabaseOrderRepository());
final reviewRepoProvider  = Provider<ReviewRepository>((ref)  => useFakes ? FakeReviewRepository()  : SupabaseReviewRepository());
final adminRepoProvider   = Provider<AdminRepository>((ref)   => useFakes ? FakeAdminRepository()   : SupabaseAdminRepository());
```
Run with fakes: `flutter run`. Run for real: `flutter run --dart-define=FAKE=false --dart-define-from-file=env.json`.

## Models (`lib/data/models.dart`)
Plain immutable classes. BE writes `fromJson`. JSON keys are the database column names (snake_case).
```dart
enum Role { customer, admin }
enum ListingStatus { active, sold, removed }
enum ListingCategory {   // not "Category": Flutter already has that class
  electronics, clothing, furniture, books, sports, other }
enum Condition { likeNew, good, fair }            // DB: 'like_new' | 'good' | 'fair'

class Profile {
  final String id;
  final String displayName;
  final String? avatarUrl;
  final Role role;
  final bool isBanned;
}

class Listing {
  final String id;
  final String sellerId;
  final String sellerName;        // joined from profiles
  final String? sellerAvatarUrl;  // joined from profiles
  final String title;
  final String description;
  final double price;
  final ListingCategory category;
  final Condition condition;
  final String? imageUrl;
  final ListingStatus status;
  final DateTime createdAt;
}

class NewListing {                 // input to ListingRepository.create
  final String title;              // 3..80 chars
  final String description;        // <= 2000 chars
  final double price;              // > 0
  final ListingCategory category;
  final Condition condition;
  final String? imagePath;         // local file path from image_picker
}

class BrowseResult {
  final List<Listing> listings;
  final bool fromCache;            // true => show the offline banner
}

class CartItem {                   // stored in SQLite
  final String listingId;
  final String sellerId;
  final String title;
  final double price;              // price when added; Checkout uses the live price
  final String? imageUrl;
  final DateTime addedAt;
}

class Address {
  final String? id;                // null = not saved yet
  final String label;              // "Home", "Work", ...
  final String recipientName;
  final String phone;
  final String street;
  final String city;
  final String postalCode;
  final bool isDefault;
}

class CardInput {                  // never stored, never sent in full
  final String number;             // digits, spaces allowed
  final String expiry;             // "MM/YY"
  final String cvv;
}

class Order {
  final String id;
  final String buyerId;
  final double total;
  final String cardBrand;          // "Visa" | "Mastercard" | "Card"
  final String cardLast4;
  final String shipRecipientName, shipPhone, shipStreet, shipCity, shipPostalCode;
  final DateTime createdAt;
  final List<OrderItem> items;
}

class OrderItem {
  final String id;
  final String listingId;
  final String sellerId;
  final String title;
  final double price;
  final String? imageUrl;
  final bool reviewed;             // a Review exists for this item
}

class Review {
  final String id;
  final String sellerId;
  final String reviewerName;
  final String? reviewerAvatarUrl;
  final int rating;                // 1..5
  final String comment;
  final DateTime createdAt;
}

class SellerRating {
  final double average;            // 0 when count == 0
  final int count;
}
```

## Exceptions (`lib/data/exceptions.dart`)
```dart
class ListingsUnavailableException implements Exception {}  // checkout: an item was sold/removed meanwhile
class BannedException implements Exception {}               // banned user tried to act
class NoAddressException implements Exception {}            // checkout without an Address
```
Any other failure is rethrown unchanged. The FE shows a generic "Something went wrong" message with a retry button.

## Repository interfaces (`lib/data/repositories.dart`)
```dart
abstract class AuthRepository {
  /// Emits null when signed out, the Profile when signed in, and again after the Profile changes.
  Stream<Profile?> watchProfile();
  Future<void> signInWithGoogle();          // opens the browser; result arrives via watchProfile
  Future<void> signOut();                   // also clears the local Cart
  Future<void> updateDisplayName(String name);
}

abstract class ListingRepository {
  /// Active Listings, newest first, max 50. Falls back to the SQLite cache when offline.
  Future<BrowseResult> browse({String? query, ListingCategory? category});
  Future<Listing> getById(String id);       // any status
  Future<List<Listing>> bySeller(String sellerId, {bool activeOnly = true});
  Future<List<Listing>> byIds(List<String> ids);  // used by the Cart to check status
  Future<Listing> create(NewListing draft); // uploads the photo first
  Future<void> remove(String id);           // Active -> Removed (own, or any if Admin)
  Future<void> markViewed(Listing listing); // SQLite
  Future<List<Listing>> recentlyViewed();   // SQLite, newest first, max 10
}

abstract class CartRepository {             // SQLite only
  Future<List<CartItem>> items();
  Future<void> add(Listing listing);        // ignores duplicates
  Future<void> remove(String listingId);
  Future<void> removeMany(List<String> listingIds);
  Future<void> clear();
}

abstract class AddressRepository {
  Future<List<Address>> mine();             // default first
  Future<Address> save(Address address);    // insert when id == null, else update
  Future<void> delete(String id);
  Future<void> setDefault(String id);
}

abstract class OrderRepository {
  /// Throws ListingsUnavailableException / BannedException / NoAddressException.
  /// Checks the card format before calling the server (throws ArgumentError if invalid).
  Future<String> checkout({required List<String> listingIds, required String addressId, required CardInput card});
  Future<List<Order>> mine();               // newest first
  Future<Order> getById(String id);
}

abstract class ReviewRepository {
  Future<List<Review>> forSeller(String sellerId);   // newest first
  Future<SellerRating> ratingFor(String sellerId);
  Future<void> submit({required String orderItemId, required String sellerId, required int rating, required String comment});
}

abstract class AdminRepository {
  Future<List<Listing>> allListings();      // every status, newest first
  Future<List<Order>> allOrders();          // newest first
  Future<List<Profile>> allProfiles();
  Future<void> setBanned(String userId, bool banned);
}
```

## Card helpers (`lib/core/card.dart`, BE writes it, FE uses it in form validators)
```dart
String? cardNumberError(String input);   // null = ok; needs exactly 16 digits after removing spaces
String? expiryError(String input, {DateTime? now}); // "MM/YY", month 01-12, not before the current month
String? cvvError(String input);          // exactly 3 digits
String cardBrand(String number);         // starts with 4 -> "Visa", 51-55 -> "Mastercard", else "Card"
String cardLast4(String number);
```
