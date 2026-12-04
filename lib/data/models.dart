enum Role { customer, admin }

enum ListingStatus { active, sold, removed }

// Not called "Category": Flutter already has a class with that name.
enum ListingCategory { electronics, clothing, furniture, books, sports, other }

enum Condition {
  likeNew('like_new'),
  good('good'),
  fair('fair');

  const Condition(this.db);
  final String db;
  static Condition fromDb(String v) => values.firstWhere((c) => c.db == v);
}

double _num(dynamic v) => (v as num).toDouble();

class Profile {
  const Profile({
    required this.id,
    required this.displayName,
    this.avatarUrl,
    required this.role,
    required this.isBanned,
  });

  final String id;
  final String displayName;
  final String? avatarUrl;
  final Role role;
  final bool isBanned;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        displayName: j['display_name'] as String,
        avatarUrl: j['avatar_url'] as String?,
        role: Role.values.byName(j['role'] as String),
        isBanned: j['is_banned'] as bool,
      );
}

class Listing {
  const Listing({
    required this.id,
    required this.sellerId,
    required this.sellerName,
    this.sellerAvatarUrl,
    required this.title,
    required this.description,
    required this.price,
    required this.category,
    required this.condition,
    this.imageUrl,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String sellerId;
  final String sellerName;
  final String? sellerAvatarUrl;
  final String title;
  final String description;
  final double price;
  final ListingCategory category;
  final Condition condition;
  final String? imageUrl;
  final ListingStatus status;
  final DateTime createdAt;

  factory Listing.fromJson(Map<String, dynamic> j) {
    final seller = j['seller'] as Map<String, dynamic>?;
    return Listing(
      id: j['id'] as String,
      sellerId: j['seller_id'] as String,
      sellerName: seller?['display_name'] as String? ?? 'Unknown',
      sellerAvatarUrl: seller?['avatar_url'] as String?,
      title: j['title'] as String,
      description: j['description'] as String? ?? '',
      price: _num(j['price']),
      category: ListingCategory.values.byName(j['category'] as String),
      condition: Condition.fromDb(j['condition'] as String),
      imageUrl: j['image_url'] as String?,
      status: ListingStatus.values.byName(j['status'] as String),
      createdAt: DateTime.parse(j['created_at'] as String),
    );
  }

  /// Same shape fromJson reads, so the SQLite cache round-trips.
  Map<String, dynamic> toJson() => {
        'id': id,
        'seller_id': sellerId,
        'seller': {'display_name': sellerName, 'avatar_url': sellerAvatarUrl},
        'title': title,
        'description': description,
        'price': price,
        'category': category.name,
        'condition': condition.db,
        'image_url': imageUrl,
        'status': status.name,
        'created_at': createdAt.toIso8601String(),
      };
}

class NewListing {
  const NewListing({
    required this.title,
    required this.description,
    required this.price,
    required this.category,
    required this.condition,
    this.imagePath,
  });

  final String title;
  final String description;
  final double price;
  final ListingCategory category;
  final Condition condition;
  final String? imagePath;
}

class BrowseResult {
  const BrowseResult({required this.listings, required this.fromCache});
  final List<Listing> listings;
  final bool fromCache;
}

class CartItem {
  const CartItem({
    required this.listingId,
    required this.sellerId,
    required this.title,
    required this.price,
    this.imageUrl,
    required this.addedAt,
  });

  final String listingId;
  final String sellerId;
  final String title;
  final double price;
  final String? imageUrl;
  final DateTime addedAt;

  factory CartItem.fromRow(Map<String, Object?> r) => CartItem(
        listingId: r['listing_id'] as String,
        sellerId: r['seller_id'] as String,
        title: r['title'] as String,
        price: (r['price'] as num).toDouble(),
        imageUrl: r['image_url'] as String?,
        addedAt: DateTime.fromMillisecondsSinceEpoch(r['added_at'] as int),
      );

  Map<String, Object?> toRow() => {
        'listing_id': listingId,
        'seller_id': sellerId,
        'title': title,
        'price': price,
        'image_url': imageUrl,
        'added_at': addedAt.millisecondsSinceEpoch,
      };
}

class Address {
  const Address({
    this.id,
    required this.label,
    required this.recipientName,
    required this.phone,
    required this.street,
    required this.city,
    required this.postalCode,
    this.isDefault = false,
  });

  final String? id;
  final String label;
  final String recipientName;
  final String phone;
  final String street;
  final String city;
  final String postalCode;
  final bool isDefault;

  factory Address.fromJson(Map<String, dynamic> j) => Address(
        id: j['id'] as String,
        label: j['label'] as String,
        recipientName: j['recipient_name'] as String,
        phone: j['phone'] as String,
        street: j['street'] as String,
        city: j['city'] as String,
        postalCode: j['postal_code'] as String,
        isDefault: j['is_default'] as bool,
      );

  /// Editable columns only. id and is_default are never sent from here.
  Map<String, dynamic> toFields() => {
        'label': label,
        'recipient_name': recipientName,
        'phone': phone,
        'street': street,
        'city': city,
        'postal_code': postalCode,
      };
}

class CardInput {
  const CardInput({required this.number, required this.expiry, required this.cvv});
  final String number;
  final String expiry;
  final String cvv;
}

class OrderItem {
  const OrderItem({
    required this.id,
    required this.listingId,
    required this.sellerId,
    required this.title,
    required this.price,
    this.imageUrl,
    required this.reviewed,
  });

  final String id;
  final String listingId;
  final String sellerId;
  final String title;
  final double price;
  final String? imageUrl;
  final bool reviewed;

  factory OrderItem.fromJson(Map<String, dynamic> j) {
    final r = j['reviews']; // object, null, or list depending on PostgREST version
    return OrderItem(
      id: j['id'] as String,
      listingId: j['listing_id'] as String,
      sellerId: j['seller_id'] as String,
      title: j['title'] as String,
      price: _num(j['price']),
      imageUrl: j['image_url'] as String?,
      reviewed: r is List ? r.isNotEmpty : r != null,
    );
  }
}

class Order {
  const Order({
    required this.id,
    required this.buyerId,
    required this.total,
    required this.cardBrand,
    required this.cardLast4,
    required this.shipRecipientName,
    required this.shipPhone,
    required this.shipStreet,
    required this.shipCity,
    required this.shipPostalCode,
    required this.createdAt,
    required this.items,
  });

  final String id;
  final String buyerId;
  final double total;
  final String cardBrand;
  final String cardLast4;
  final String shipRecipientName;
  final String shipPhone;
  final String shipStreet;
  final String shipCity;
  final String shipPostalCode;
  final DateTime createdAt;
  final List<OrderItem> items;

  factory Order.fromJson(Map<String, dynamic> j) => Order(
        id: j['id'] as String,
        buyerId: j['buyer_id'] as String,
        total: _num(j['total']),
        cardBrand: j['card_brand'] as String,
        cardLast4: j['card_last4'] as String,
        shipRecipientName: j['ship_recipient_name'] as String,
        shipPhone: j['ship_phone'] as String,
        shipStreet: j['ship_street'] as String,
        shipCity: j['ship_city'] as String,
        shipPostalCode: j['ship_postal_code'] as String,
        createdAt: DateTime.parse(j['created_at'] as String),
        items: ((j['order_items'] as List?) ?? const [])
            .map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class Review {
  const Review({
    required this.id,
    required this.sellerId,
    required this.reviewerName,
    this.reviewerAvatarUrl,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final String id;
  final String sellerId;
  final String reviewerName;
  final String? reviewerAvatarUrl;
  final int rating;
  final String comment;
  final DateTime createdAt;

  factory Review.fromJson(Map<String, dynamic> j) {
    final reviewer = j['reviewer'] as Map<String, dynamic>?;
    return Review(
      id: j['id'] as String,
      sellerId: j['seller_id'] as String,
      reviewerName: reviewer?['display_name'] as String? ?? 'Unknown',
      reviewerAvatarUrl: reviewer?['avatar_url'] as String?,
      rating: j['rating'] as int,
      comment: j['comment'] as String? ?? '',
      createdAt: DateTime.parse(j['created_at'] as String),
    );
  }
}

class SellerRating {
  const SellerRating({required this.average, required this.count});
  final double average;
  final int count;

  factory SellerRating.fromJson(Map<String, dynamic> j) =>
      SellerRating(average: _num(j['average']), count: j['review_count'] as int);
}
