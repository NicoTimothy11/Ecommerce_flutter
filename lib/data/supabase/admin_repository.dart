import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';
import '../repositories.dart';
import 'listing_repository.dart';
import 'order_repository.dart';

// Every query here relies on RLS's is_admin(): a Customer calling them gets only their own rows.
class SupabaseAdminRepository implements AdminRepository {
  SupabaseClient get _db => Supabase.instance.client;

  @override
  Future<List<Listing>> allListings() async {
    final rows = await _db
        .from('listings')
        .select(kListingSelect)
        .order('created_at', ascending: false)
        .limit(200);
    return rows.map(Listing.fromJson).toList();
  }

  @override
  Future<List<Order>> allOrders() async {
    final rows = await _db
        .from('orders')
        .select(kOrderSelect)
        .order('created_at', ascending: false);
    return rows.map(Order.fromJson).toList();
  }

  @override
  Future<List<Profile>> allProfiles() async {
    final rows = await _db.from('profiles').select().order('display_name');
    return rows.map(Profile.fromJson).toList();
  }

  @override
  Future<void> setBanned(String userId, bool banned) async {
    await _db.rpc(
      'admin_set_banned',
      params: {'p_user_id': userId, 'p_banned': banned},
    );
  }
}
