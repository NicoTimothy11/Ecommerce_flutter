class LocalDb {
  static Database? _db;
  static Future<Database> get() async => _db ??= await openDatabase(
        p.join(await getDatabasesPath(), 'marketplace.db'),
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''create table cart_items (
            listing_id text primary key, seller_id text not null, title text not null,
            price real not null, image_url text, added_at integer not null)''');
          await db.execute('''create table cached_listings (
            id text primary key, json text not null, position integer not null)''');
          await db.execute('''create table recently_viewed (
            listing_id text primary key, json text not null, viewed_at integer not null)''');
        },
      );
}
