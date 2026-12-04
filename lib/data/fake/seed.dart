import '../models.dart';

const seedSellers = [
  Profile(id: 'u1', displayName: 'Alex Rivera', role: Role.customer, isBanned: false),
  Profile(id: 'u2', displayName: 'Jamie Cruz', role: Role.customer, isBanned: false),
  Profile(id: 'u3', displayName: 'Sam Lee', role: Role.customer, isBanned: false),
  Profile(id: 'u4', displayName: 'Pat Garcia', role: Role.customer, isBanned: false),
  Profile(id: 'u5', displayName: 'Robin Tan', role: Role.customer, isBanned: false),
];

// Mirrors supabase/sql/06_seed.sql so fake mode and the real backend look alike.
final seedListings = <Listing>[
  _l(1, 1, 'iPhone 12 64GB', 'Battery health 85%. Small scratch on the back, screen perfect.', 320, ListingCategory.electronics, Condition.good),
  _l(2, 2, 'Noise Cancelling Headphones', 'Works great, comes with the case and cable.', 150, ListingCategory.electronics, Condition.likeNew),
  _l(3, 3, 'Dell 24-inch Monitor', '1080p IPS. One dead pixel near the corner.', 70, ListingCategory.electronics, Condition.fair),
  _l(4, 4, 'Denim Jacket (M)', 'Worn a few times, no stains.', 25, ListingCategory.clothing, Condition.likeNew),
  _l(5, 5, 'Running Shoes Size 42', 'Used for one season, soles still good.', 30, ListingCategory.clothing, Condition.good),
  _l(6, 1, 'Winter Coat (L)', 'Warm. Zipper replaced last year.', 45, ListingCategory.clothing, Condition.fair),
  _l(7, 2, 'Wooden Desk Lamp', 'Warm light, bulb included.', 18, ListingCategory.furniture, Condition.good),
  _l(8, 3, 'White Bookshelf', 'Five shelves. Pick-up only.', 40, ListingCategory.furniture, Condition.good),
  _l(9, 4, 'Office Chair', 'Adjustable height, armrest slightly worn.', 55, ListingCategory.furniture, Condition.fair),
  _l(10, 5, 'Floor Lamp', 'Tall black lamp, dimmable.', 22, ListingCategory.furniture, Condition.likeNew),
  _l(11, 1, 'Clean Code Paperback', 'Some highlights in chapter 2.', 12, ListingCategory.books, Condition.good),
  _l(12, 2, 'Algorithms Textbook', 'Hardcover, 3rd edition.', 35, ListingCategory.books, Condition.good),
  _l(13, 3, 'Set of 5 Mystery Novels', 'Paperbacks, each read once.', 15, ListingCategory.books, Condition.likeNew),
  _l(14, 4, 'Mountain Bike', '21 speeds, new brake pads.', 180, ListingCategory.sports, Condition.good),
  _l(15, 5, 'Yoga Mat', 'Purple, 6mm, washed.', 10, ListingCategory.sports, Condition.likeNew),
  _l(16, 1, 'Basketball', 'Indoor/outdoor, holds air well.', 8, ListingCategory.sports, Condition.fair),
  _l(17, 2, 'Acoustic Guitar', 'With strap and spare strings.', 90, ListingCategory.other, Condition.good),
  _l(18, 3, 'Board Game Bundle', 'Three games, all pieces included.', 28, ListingCategory.other, Condition.good),
];

final seedReviews = <Review>[
  _r('u1', 'Jamie Cruz', 5, 'Fast shipping, exactly as described.'),
  _r('u1', 'Sam Lee', 4, 'Good seller, small scratch not mentioned.'),
  _r('u2', 'Alex Rivera', 5, 'Great communication.'),
  _r('u3', 'Pat Garcia', 3, 'Item was okay, packaging could be better.'),
  _r('u4', 'Robin Tan', 5, 'Would buy again!'),
];

Listing _l(int n, int seller, String title, String desc, double price,
        ListingCategory cat, Condition cond) =>
    Listing(
      id: 'l$n',
      sellerId: 'u$seller',
      sellerName: seedSellers[seller - 1].displayName,
      title: title,
      description: desc,
      price: price,
      category: cat,
      condition: cond,
      imageUrl: 'https://placehold.co/600x600/png?text=${title.replaceAll(' ', '+')}',
      status: ListingStatus.active,
      createdAt: DateTime.now().subtract(Duration(hours: n)),
    );

int _rn = 0;
Review _r(String seller, String name, int rating, String comment) => Review(
      id: 'r${++_rn}',
      sellerId: seller,
      reviewerName: name,
      rating: rating,
      comment: comment,
      createdAt: DateTime.now().subtract(Duration(days: _rn)),
    );
