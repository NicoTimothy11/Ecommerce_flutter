import '../models.dart';
import '../repositories.dart';
import 'mock_data.dart';

class FakeReviewRepository implements ReviewRepository {
  FakeReviewRepository({FakeStore? store})
      : _store = store ?? fakeStore,
        _reviews = (store ?? fakeStore).reviews,
        _orders = (store ?? fakeStore).orders;

  final FakeStore _store;
  final List<Review> _reviews;
  final List<Order> _orders;

  @override
  Future<List<Review>> forSeller(String sellerId) async {
    await Future.delayed(fakeDelay);
    final reviews = _reviews.where((r) => r.sellerId == sellerId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return reviews;
  }

  @override
  Future<SellerRating> ratingFor(String sellerId) async {
    await Future.delayed(fakeDelay);
    final reviews = _reviews.where((r) => r.sellerId == sellerId).toList();
    if (reviews.isEmpty) return const SellerRating(average: 0, count: 0);
    final total = reviews.fold<int>(0, (sum, r) => sum + r.rating);
    return SellerRating(
      average: total / reviews.length,
      count: reviews.length,
    );
  }

  @override
  Future<void> submit({
    required String orderItemId,
    required String sellerId,
    required int rating,
    required String comment,
  }) async {
    await Future.delayed(fakeDelay);
    final index = _orders.indexWhere((o) => o.items.any((i) => i.id == orderItemId));
    if (index < 0) return;
    final order = _orders[index];
    final item = order.items.firstWhere((i) => i.id == orderItemId);
    if (item.reviewed) return;
    _orders[index] = Order(
      id: order.id,
      buyerId: order.buyerId,
      total: order.total,
      cardBrand: order.cardBrand,
      cardLast4: order.cardLast4,
      shipRecipientName: order.shipRecipientName,
      shipPhone: order.shipPhone,
      shipStreet: order.shipStreet,
      shipCity: order.shipCity,
      shipPostalCode: order.shipPostalCode,
      createdAt: order.createdAt,
      items: [
        for (final existing in order.items)
          if (existing.id == orderItemId)
            OrderItem(
              id: existing.id,
              listingId: existing.listingId,
              sellerId: existing.sellerId,
              title: existing.title,
              price: existing.price,
              imageUrl: existing.imageUrl,
              reviewed: true,
            )
          else
            existing,
      ],
    );
    final me = _store.me;
    _reviews.add(Review(
      id: 'r${DateTime.now().microsecondsSinceEpoch}',
      sellerId: sellerId,
      reviewerName: me.displayName,
      reviewerAvatarUrl: me.avatarUrl,
      rating: rating,
      comment: comment,
      createdAt: DateTime.now(),
    ));
  }
}
