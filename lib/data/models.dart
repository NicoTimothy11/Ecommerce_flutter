enum Role { customer, admin }
enum ListingStatus { active, sold, removed }
enum Category { electronics, clothing, furniture, books, sports, other }
enum Condition { likeNew, good, fair } // DB: 'like_new' | 'good' | 'fair'

class Profile {
  final String id;
  final String displayName;
  final String? avatarUrl;
  final Role role;
  final bool isBanned;

  const Profile({
    required this.id,
    required this.displayName,
    this.avatarUrl,
    required this.role,
    required this.isBanned,
  });
}

class Listing {
  final String id;
  final String sellerId;
  final String sellerName; // joined from profiles
  final String? sellerAvatarUrl; // joined from profiles
  final String title;
  final String description;
  final double price;
  final Category category;
  final Condition condition;
  final String? imageUrl;
  final ListingStatus status;
  final DateTime createdAt;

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
}

class NewListing {
  final String title; // 3..80 chars
  final String description; // <= 2000 chars
  final double price; // > 0
  final Category category;
  final Condition condition;
  final String? imagePath; // local file path from image_picker

  const NewListing({
    required this.title,
    required this.description,
    required this.price,
    required this.category,
    required this.condition,
    this.imagePath,
  });
}

class BrowseResult {
  final List<Listing> listings;
  final bool fromCache; // true => show the offline banner

  const BrowseResult({required this.listings, required this.fromCache});
}

class CartItem {
  final String listingId;
  final String sellerId;
  final String title;
  final double price; // price when added; Checkout uses the live price
  final String? imageUrl;
  final DateTime addedAt;

  const CartItem({
    required this.listingId,
    required this.sellerId,
    required this.title,
    required this.price,
    this.imageUrl,
    required this.addedAt,
  });
}

class Address {
  final String? id; // null = not saved yet
  final String label; // "Home", "Work", ...
  final String recipientName;
  final String phone;
  final String street;
  final String city;
  final String postalCode;
  final bool isDefault;

  const Address({
    this.id,
    required this.label,
    required this.recipientName,
    required this.phone,
    required this.street,
    required this.city,
    required this.postalCode,
    required this.isDefault,
  });
}

class CardInput {
  final String number; // digits, spaces allowed
  final String expiry; // "MM/YY"
  final String cvv;

  const CardInput({required this.number, required this.expiry, required this.cvv});
}

class Order {
  final String id;
  final String buyerId;
  final double total;
  final String cardBrand; // "Visa" | "Mastercard" | "Card"
  final String cardLast4;
  final String shipRecipientName, shipPhone, shipStreet, shipCity, shipPostalCode;
  final DateTime createdAt;
  final List<OrderItem> items;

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
}

class OrderItem {
  final String id;
  final String listingId;
  final String sellerId;
  final String title;
  final double price;
  final String? imageUrl;
  final bool reviewed; // a Review exists for this item

  const OrderItem({
    required this.id,
    required this.listingId,
    required this.sellerId,
    required this.title,
    required this.price,
    this.imageUrl,
    required this.reviewed,
  });
}

class Review {
  final String id;
  final String sellerId;
  final String reviewerName;
  final String? reviewerAvatarUrl;
  final int rating; // 1..5
  final String comment;
  final DateTime createdAt;

  const Review({
    required this.id,
    required this.sellerId,
    required this.reviewerName,
    this.reviewerAvatarUrl,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });
}

class SellerRating {
  final double average; // 0 when count == 0
  final int count;

  const SellerRating({required this.average, required this.count});
}
