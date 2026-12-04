import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/card.dart';
import '../exceptions.dart';
import '../models.dart';
import '../repositories.dart';

const kOrderSelect = '*, order_items(*, reviews(id))';

class SupabaseOrderRepository implements OrderRepository {
  SupabaseClient get _db => Supabase.instance.client;

  @override
  Future<String> checkout({
    required List<String> listingIds,
    required String addressId,
    required CardInput card,
  }) async {
    if (cardNumberError(card.number) != null ||
        expiryError(card.expiry) != null ||
        cvvError(card.cvv) != null) {
      throw ArgumentError('invalid card');
    }
    try {
      // Only the brand and last 4 digits leave the phone.
      final id = await _db.rpc(
        'checkout',
        params: {
          'p_listing_ids': listingIds,
          'p_address_id': addressId,
          'p_card_brand': cardBrand(card.number),
          'p_card_last4': cardLast4(card.number),
        },
      );
      return id as String;
    } on PostgrestException catch (e) {
      switch (e.message) {
        case 'unavailable':
          throw ListingsUnavailableException();
        case 'banned':
          throw BannedException();
        case 'invalid_address':
          throw NoAddressException();
      }
      rethrow;
    }
  }

  @override
  Future<List<Order>> mine() async {
    // Filter by buyer: an Admin's RLS would otherwise return everyone's Orders.
    final rows = await _db
        .from('orders')
        .select(kOrderSelect)
        .eq('buyer_id', _db.auth.currentUser!.id)
        .order('created_at', ascending: false);
    return rows.map(Order.fromJson).toList();
  }

  @override
  Future<Order> getById(String id) async {
    final row = await _db
        .from('orders')
        .select(kOrderSelect)
        .eq('id', id)
        .single();
    return Order.fromJson(row);
  }
}
