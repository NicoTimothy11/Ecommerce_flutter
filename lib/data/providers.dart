import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fake/fake_address_repository.dart';
import 'fake/fake_admin_repository.dart';
import 'fake/fake_auth_repository.dart';
import 'fake/fake_cart_repository.dart';
import 'fake/fake_listing_repository.dart';
import 'fake/fake_order_repository.dart';
import 'fake/fake_review_repository.dart';
import 'models.dart';
import 'repositories.dart';
import 'supabase/stubs.dart';

const useFakes = bool.fromEnvironment('FAKE', defaultValue: true);

final authRepoProvider = Provider<AuthRepository>((ref) =>
    useFakes ? FakeAuthRepository() : SupabaseAuthRepository());
final listingRepoProvider = Provider<ListingRepository>((ref) =>
    useFakes ? FakeListingRepository() : SupabaseListingRepository());
final cartRepoProvider = Provider<CartRepository>((ref) =>
    useFakes ? FakeCartRepository() : SqliteCartRepository());
final addressRepoProvider = Provider<AddressRepository>((ref) =>
    useFakes ? FakeAddressRepository() : SupabaseAddressRepository());
final orderRepoProvider = Provider<OrderRepository>((ref) =>
    useFakes ? FakeOrderRepository() : SupabaseOrderRepository());
final reviewRepoProvider = Provider<ReviewRepository>((ref) =>
    useFakes ? FakeReviewRepository() : SupabaseReviewRepository());
final adminRepoProvider = Provider<AdminRepository>((ref) =>
    useFakes ? FakeAdminRepository() : SupabaseAdminRepository());

final profileProvider =
    StreamProvider<Profile?>((ref) => ref.watch(authRepoProvider).watchProfile());

final browseProvider = FutureProvider.family<BrowseResult, (String, Category?)>(
    (ref, args) => ref
        .watch(listingRepoProvider)
        .browse(query: args.$1, category: args.$2));

final cartItemsProvider =
    FutureProvider<List<CartItem>>((ref) => ref.watch(cartRepoProvider).items());

final ordersProvider =
    FutureProvider<List<Order>>((ref) => ref.watch(orderRepoProvider).mine());

final myListingsProvider = FutureProvider.family<List<Listing>, String>(
    (ref, sellerId) =>
        ref.watch(listingRepoProvider).bySeller(sellerId, activeOnly: false));
