import 'package:sqflite/sqflite.dart';

import '../models.dart';
import '../repositories.dart';
import 'db.dart';

class SqliteCartRepository implements CartRepository {
  @override
  Future<List<CartItem>> items() async {
    final db = await LocalDb.get();
    final rows = await db.query('cart_items', orderBy: 'added_at desc');
    return rows.map(CartItem.fromRow).toList();
  }

  @override
  Future<void> add(Listing listing) async {
    final db = await LocalDb.get();
    final item = CartItem(
      listingId: listing.id,
      sellerId: listing.sellerId,
      title: listing.title,
      price: listing.price,
      imageUrl: listing.imageUrl,
      addedAt: DateTime.now(),
    );
    await db.insert(
      'cart_items',
      item.toRow(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  @override
  Future<void> remove(String listingId) async {
    final db = await LocalDb.get();
    await db.delete(
      'cart_items',
      where: 'listing_id = ?',
      whereArgs: [listingId],
    );
  }

  @override
  Future<void> removeMany(List<String> listingIds) async {
    if (listingIds.isEmpty) return;
    final db = await LocalDb.get();
    final marks = List.filled(listingIds.length, '?').join(',');
    await db.delete(
      'cart_items',
      where: 'listing_id in ($marks)',
      whereArgs: listingIds,
    );
  }

  @override
  Future<void> clear() async {
    final db = await LocalDb.get();
    await db.delete('cart_items');
  }
}
