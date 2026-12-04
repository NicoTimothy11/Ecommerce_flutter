import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models.dart';

import 'fake/fakes.dart';
import 'fake/seed.dart';
import 'local/cart_repository.dart';
import 'repositories.dart';
import 'supabase/address_repository.dart';
import 'supabase/admin_repository.dart';
import 'supabase/auth_repository.dart';
import 'supabase/listing_repository.dart';
import 'supabase/order_repository.dart';
import 'supabase/review_repository.dart';

/// flutter run                     -> fakes (default)
/// flutter run --dart-define=FAKE=false --dart-define-from-file=env.json -> real Supabase
const useFakes = bool.fromEnvironment('FAKE', defaultValue: true);

// Fakes are cross-wired (orders mark listings sold, new listings get the signed-in
// seller...), hence the casts: they only run when useFakes is true.
Profile? Function() _me(Ref ref) =>
    () => (ref.read(authRepoProvider) as FakeAuthRepository).current;

final authRepoProvider = Provider<AuthRepository>(
  (ref) => useFakes ? FakeAuthRepository() : SupabaseAuthRepository(),
);
final listingRepoProvider = Provider<ListingRepository>(
  (ref) => useFakes
      ? FakeListingRepository(seed: seedListings, currentUser: _me(ref))
      : SupabaseListingRepository(),
);
final cartRepoProvider = Provider<CartRepository>(
  (ref) => useFakes ? FakeCartRepository() : SqliteCartRepository(),
);
final addressRepoProvider = Provider<AddressRepository>(
  (ref) => useFakes ? FakeAddressRepository() : SupabaseAddressRepository(),
);
final orderRepoProvider = Provider<OrderRepository>(
  (ref) => useFakes
      ? FakeOrderRepository(
          listings: ref.read(listingRepoProvider) as FakeListingRepository,
          addresses: ref.read(addressRepoProvider) as FakeAddressRepository,
          currentUser: _me(ref),
        )
      : SupabaseOrderRepository(),
);
final reviewRepoProvider = Provider<ReviewRepository>(
  (ref) => useFakes
      ? FakeReviewRepository(seed: seedReviews)
      : SupabaseReviewRepository(),
);
final adminRepoProvider = Provider<AdminRepository>(
  (ref) => useFakes
      ? FakeAdminRepository(
          auth: ref.read(authRepoProvider) as FakeAuthRepository,
          listings: ref.read(listingRepoProvider) as FakeListingRepository,
          orders: ref.read(orderRepoProvider) as FakeOrderRepository,
        )
      : SupabaseAdminRepository(),
);

final profileProvider = StreamProvider<Profile?>(
  (ref) => ref.watch(authRepoProvider).watchProfile(),
);

final browseProvider =
    FutureProvider.family<BrowseResult, (String, ListingCategory?)>(
      (ref, args) => ref
          .watch(listingRepoProvider)
          .browse(query: args.$1, category: args.$2),
    );

final cartItemsProvider = FutureProvider<List<CartItem>>(
  (ref) => ref.watch(cartRepoProvider).items(),
);

final ordersProvider = FutureProvider<List<Order>>(
  (ref) => ref.watch(orderRepoProvider).mine(),
);

final myListingsProvider = FutureProvider.family<List<Listing>, String>(
  (ref, sellerId) =>
      ref.watch(listingRepoProvider).bySeller(sellerId, activeOnly: false),
);
