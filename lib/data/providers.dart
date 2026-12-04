import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fake/fakes.dart';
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

final authRepoProvider = Provider<AuthRepository>(
    (ref) => useFakes ? FakeAuthRepository() : SupabaseAuthRepository());
final listingRepoProvider = Provider<ListingRepository>(
    (ref) => useFakes ? FakeListingRepository() : SupabaseListingRepository());
final cartRepoProvider = Provider<CartRepository>(
    (ref) => useFakes ? FakeCartRepository() : SqliteCartRepository());
final addressRepoProvider = Provider<AddressRepository>(
    (ref) => useFakes ? FakeAddressRepository() : SupabaseAddressRepository());
final orderRepoProvider = Provider<OrderRepository>(
    (ref) => useFakes ? FakeOrderRepository() : SupabaseOrderRepository());
final reviewRepoProvider = Provider<ReviewRepository>(
    (ref) => useFakes ? FakeReviewRepository() : SupabaseReviewRepository());
final adminRepoProvider = Provider<AdminRepository>(
    (ref) => useFakes ? FakeAdminRepository() : SupabaseAdminRepository());
