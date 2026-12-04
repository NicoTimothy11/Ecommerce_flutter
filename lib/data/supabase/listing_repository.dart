import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../exceptions.dart';
import '../local/db.dart';
import '../models.dart';
import '../repositories.dart';

/// Every Listing query uses this, so sellerName/sellerAvatarUrl are filled.
const kListingSelect = '*, seller:profiles(display_name, avatar_url)';
const _bucket = 'listing-images';

class SupabaseListingRepository implements ListingRepository {
  SupabaseClient get _db => Supabase.instance.client;
  String get _uid => _db.auth.currentUser!.id;

  @override
  Future<BrowseResult> browse({
    String? query,
    ListingCategory? category,
  }) async {
    final text = query?.trim() ?? '';
    try {
      var q = _db
          .from('listings')
          .select(kListingSelect)
          .eq('status', 'active');
      if (category != null) q = q.eq('category', category.name);
      if (text.isNotEmpty) q = q.ilike('title', '%$text%');
      final rows = await q.order('created_at', ascending: false).limit(50);
      final list = rows.map(Listing.fromJson).toList();
      if (category == null && text.isEmpty)
        await LocalDb.saveListingCache(list);
      return BrowseResult(listings: list, fromCache: false);
    } on PostgrestException {
      rethrow; // the server answered with an error: not an offline case
    } catch (_) {
      // shortcut: any other failure is treated as "offline"; fine for a demo.
      final lower = text.toLowerCase();
      final cached = await LocalDb.readListingCache();
      return BrowseResult(
        listings: cached
            .where((l) => category == null || l.category == category)
            .where((l) => l.title.toLowerCase().contains(lower))
            .toList(),
        fromCache: true,
      );
    }
  }

  @override
  Future<Listing> getById(String id) async {
    final row = await _db
        .from('listings')
        .select(kListingSelect)
        .eq('id', id)
        .single();
    return Listing.fromJson(row);
  }

  @override
  Future<List<Listing>> bySeller(
    String sellerId, {
    bool activeOnly = true,
  }) async {
    var q = _db
        .from('listings')
        .select(kListingSelect)
        .eq('seller_id', sellerId);
    if (activeOnly) q = q.eq('status', 'active');
    final rows = await q.order('created_at', ascending: false);
    return rows.map(Listing.fromJson).toList();
  }

  @override
  Future<List<Listing>> byIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final rows = await _db
        .from('listings')
        .select(kListingSelect)
        .inFilter('id', ids);
    return rows.map(Listing.fromJson).toList();
  }

  @override
  Future<Listing> create(NewListing draft) async {
    String? imageUrl;
    final localPath = draft.imagePath;
    if (localPath != null) {
      final millis = DateTime.now().millisecondsSinceEpoch;
      final storagePath = '$_uid/$millis.jpg'; // first folder must be the user id (storage policy)
      await _db.storage.from(_bucket).upload(storagePath, File(localPath));
      imageUrl = _db.storage.from(_bucket).getPublicUrl(storagePath);
    }
    try {
      final row = await _db
          .from('listings')
          .insert({
            'title': draft.title.trim(),
            'description': draft.description.trim(),
            'price': draft.price,
            'category': draft.category.name,
            'condition': draft.condition.db,
            'image_url': imageUrl,
          })
          .select(kListingSelect)
          .single();
      return Listing.fromJson(row);
    } on PostgrestException catch (e) {
      if (e.code == '42501')
        throw BannedException(); // RLS refused: user is banned
      rethrow;
    }
  }

  @override
  Future<void> remove(String id) async {
    await _db.from('listings').update({'status': 'removed'}).eq('id', id);
  }

  @override
  Future<void> markViewed(Listing listing) => LocalDb.markViewed(listing);

  @override
  Future<List<Listing>> recentlyViewed() => LocalDb.recentlyViewed();
}
