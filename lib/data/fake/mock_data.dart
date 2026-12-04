import '../models.dart';

/// Flip to Role.admin to exercise the Admin screens with the fake profile `me`.
const fakeRole = Role.customer;

const fakeDelay = Duration(milliseconds: 300);

/// One mutable store shared by all fake repositories so writes (checkout,
/// ban, review) are visible through every interface.
class FakeStore {
  final List<Profile> profiles;
  final List<Listing> listings;
  final List<CartItem> cartItems;
  final List<Address> addresses;
  final List<Order> orders;
  final List<Review> reviews;

  FakeStore()
      : profiles = <Profile>[
          const Profile(id: 'me', displayName: 'Alex (you)', role: fakeRole, isBanned: false),
          const Profile(id: 'seller_b', displayName: 'Blair', role: Role.customer, isBanned: false),
          const Profile(id: 'seller_c', displayName: 'Casey', role: Role.customer, isBanned: false),
        ],
        listings = <Listing>[
          Listing(
            id: 'l1', sellerId: 'seller_b', sellerName: 'Blair',
            title: 'Wireless headphones', description: 'Over-ear, barely used',
            price: 45, category: Category.electronics, condition: Condition.likeNew,
            status: ListingStatus.active, createdAt: DateTime.utc(2026, 11, 20, 10),
          ),
          Listing(
            id: 'l2', sellerId: 'seller_c', sellerName: 'Casey',
            title: 'Denim jacket', description: 'Size M, great condition',
            price: 30, category: Category.clothing, condition: Condition.good,
            status: ListingStatus.active, createdAt: DateTime.utc(2026, 11, 21, 10),
          ),
          Listing(
            id: 'l3', sellerId: 'seller_b', sellerName: 'Blair',
            title: 'Vintage table lamp', description: 'Warm light, works perfectly',
            price: 24.5, category: Category.furniture, condition: Condition.good,
            status: ListingStatus.active, createdAt: DateTime.utc(2026, 11, 22, 10),
          ),
          Listing(
            id: 'l4', sellerId: 'seller_c', sellerName: 'Casey',
            title: 'Dart in Action', description: 'Paperback, a few notes inside',
            price: 12, category: Category.books, condition: Condition.fair,
            status: ListingStatus.active, createdAt: DateTime.utc(2026, 11, 23, 10),
          ),
          Listing(
            id: 'l5', sellerId: 'me', sellerName: 'Alex (you)',
            title: 'Yoga mat', description: 'Non-slip, cleaned after every use',
            price: 18, category: Category.sports, condition: Condition.likeNew,
            status: ListingStatus.active, createdAt: DateTime.utc(2026, 11, 24, 10),
          ),
          Listing(
            id: 'l6', sellerId: 'seller_b', sellerName: 'Blair',
            title: 'Board game night', description: 'Complete with all pieces',
            price: 15, category: Category.other, condition: Condition.good,
            status: ListingStatus.active, createdAt: DateTime.utc(2026, 11, 25, 10),
          ),
          Listing(
            id: 'l7', sellerId: 'seller_c', sellerName: 'Casey',
            title: 'Bluetooth speaker', description: 'Pocket sized, loud',
            price: 35, category: Category.electronics, condition: Condition.good,
            status: ListingStatus.active, createdAt: DateTime.utc(2026, 11, 26, 10),
          ),
          Listing(
            id: 'l8', sellerId: 'seller_b', sellerName: 'Blair',
            title: 'Wooden chair', description: 'Solid oak, minor scratches',
            price: 40, category: Category.furniture, condition: Condition.fair,
            status: ListingStatus.active, createdAt: DateTime.utc(2026, 11, 27, 10),
          ),
          Listing(
            id: 'l9', sellerId: 'seller_c', sellerName: 'Casey',
            title: 'Running shoes', description: 'Size 42, well used',
            price: 28, category: Category.clothing, condition: Condition.fair,
            status: ListingStatus.sold, createdAt: DateTime.utc(2026, 11, 28, 10),
          ),
          Listing(
            id: 'l10', sellerId: 'seller_b', sellerName: 'Blair',
            title: 'Novel collection', description: 'Five paperbacks',
            price: 9, category: Category.books, condition: Condition.good,
            status: ListingStatus.removed, createdAt: DateTime.utc(2026, 11, 29, 10),
          ),
        ],
        cartItems = <CartItem>[
          CartItem(
            listingId: 'l1', sellerId: 'seller_b', title: 'Wireless headphones',
            price: 45, addedAt: DateTime.utc(2026, 11, 30, 10),
          ),
        ],
        addresses = <Address>[
          const Address(
            id: 'addr1', label: 'Home', recipientName: 'Alex',
            phone: '555-0100', street: '12 Main St', city: 'Springfield',
            postalCode: '12345', isDefault: true,
          ),
          const Address(
            id: 'addr2', label: 'Work', recipientName: 'Alex',
            phone: '555-0101', street: '8 Office Ave', city: 'Springfield',
            postalCode: '12345', isDefault: false,
          ),
        ],
        orders = <Order>[
          Order(
            id: 'o1', buyerId: 'me', total: 57, cardBrand: 'Visa', cardLast4: '4242',
            shipRecipientName: 'Alex', shipPhone: '555-0100', shipStreet: '12 Main St',
            shipCity: 'Springfield', shipPostalCode: '12345',
            createdAt: DateTime.utc(2026, 11, 25, 12),
            items: [
              OrderItem(
                id: 'oi1', listingId: 'l2', sellerId: 'seller_c', title: 'Denim jacket',
                price: 30, reviewed: true,
              ),
              OrderItem(
                id: 'oi2', listingId: 'l3', sellerId: 'seller_b', title: 'Vintage table lamp',
                price: 27, reviewed: false,
              ),
            ],
          ),
        ],
        reviews = <Review>[
          Review(
            id: 'r1', sellerId: 'seller_b', reviewerName: 'Casey', rating: 5,
            comment: 'Fast handover, lamp was as described',
            createdAt: DateTime.utc(2026, 11, 26, 12),
          ),
          Review(
            id: 'r2', sellerId: 'seller_b', reviewerName: 'Alex', rating: 4,
            comment: 'Great communication', createdAt: DateTime.utc(2026, 11, 27, 12),
          ),
          Review(
            id: 'r3', sellerId: 'seller_c', reviewerName: 'Blair', rating: 5,
            comment: 'Jacket fits perfectly', createdAt: DateTime.utc(2026, 11, 28, 12),
          ),
          Review(
            id: 'r4', sellerId: 'seller_c', reviewerName: 'Alex', rating: 3,
            comment: 'Good value', createdAt: DateTime.utc(2026, 11, 29, 12),
          ),
        ];

  Profile get me => profiles.firstWhere((p) => p.id == 'me');
}

final fakeStore = FakeStore();
