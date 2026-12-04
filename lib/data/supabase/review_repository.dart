import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';
import '../repositories.dart';

// reviews has two FKs to profiles, so the join names which one to follow.
const _reviewSelect =
    '*, reviewer:profiles!reviews_reviewer_id_fkey(display_name, avatar_url)';

class SupabaseReviewRepository implements ReviewRepository {
  SupabaseClient get _db => Supabase.instance.client;

  @override
  Future<List<Review>> forSeller(String sellerId) async {
    final rows = await _db
        .from('reviews')
        .select(_reviewSelect)
        .eq('seller_id', sellerId)
        .order('created_at', ascending: false);
    return rows.map(Review.fromJson).toList();
  }

  @override
  Future<SellerRating> ratingFor(String sellerId) async {
    final row = await _db
        .from('seller_ratings')
        .select()
        .eq('seller_id', sellerId)
        .maybeSingle();
    return row == null
        ? const SellerRating(average: 0, count: 0)
        : SellerRating.fromJson(row);
  }

  @override
  Future<void> submit({
    required String orderItemId,
    required String sellerId,
    required int rating,
    required String comment,
  }) async {
    await _db.from('reviews').insert({
      'order_item_id': orderItemId,
      'seller_id': sellerId,
      'rating': rating,
      'comment': comment.trim(),
    });
  }
}
