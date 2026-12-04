import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models.dart';

class LocalDb {
  LocalDb._();

  static Database? _db;

  static Future<Database> get() async => _db ??= await openDatabase(
        p.join(await getDatabasesPath(), 'marketplace.db'),
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''
            create table cart_items (
              listing_id text primary key,
              seller_id  text not null,
              title      text not null,
              price      real not null,
              image_url  text,
              added_at   integer not null
            )''');
          await db.execute('''
            create table cached_listings (
              id       text primary key,
              json     text not null,
              position integer not null
            )''');
          await db.execute('''
            create table recently_viewed (
              listing_id text primary key,
              json       text not null,
              viewed_at  integer not null
            )''');
        },
      );

  static Listing _decode(Object? json) =>
      Listing.fromJson(jsonDecode(json as String) as Map<String, dynamic>);

  /// Replaces the offline cache with the latest unfiltered browse result.
  static Future<void> saveListingCache(List<Listing> listings) async {
    final db = await get();
    await db.transaction((txn) async {
      await txn.delete('cached_listings');
      for (var i = 0; i < listings.length; i++) {
        await txn.insert('cached_listings', {
          'id': listings[i].id,
          'json': jsonEncode(listings[i].toJson()),
          'position': i,
        });
      }
    });
  }

  static Future<List<Listing>> readListingCache() async {
    final db = await get();
    final rows = await db.query('cached_listings', orderBy: 'position');
    return rows.map((r) => _decode(r['json'])).toList();
  }

  static Future<void> markViewed(Listing listing) async {
    final db = await get();
    await db.insert(
      'recently_viewed',
      {
        'listing_id': listing.id,
        'json': jsonEncode(listing.toJson()),
        'viewed_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.execute('''
      delete from recently_viewed where listing_id not in (
        select listing_id from recently_viewed order by viewed_at desc limit 10
      )''');
  }

  static Future<List<Listing>> recentlyViewed() async {
    final db = await get();
    final rows = await db.query('recently_viewed', orderBy: 'viewed_at desc');
    return rows.map((r) => _decode(r['json'])).toList();
  }

  /// Called on sign-out: the Cart and history belong to the user who leaves.
  static Future<void> clearUserData() async {
    final db = await get();
    await db.delete('cart_items');
    await db.delete('recently_viewed');
  }
}
