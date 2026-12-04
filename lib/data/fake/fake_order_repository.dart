import '../../core/card.dart';
import '../exceptions.dart';
import '../models.dart';
import '../repositories.dart';
import 'fake_listing_repository.dart';
import 'mock_data.dart';

class FakeOrderRepository implements OrderRepository {
  FakeOrderRepository({FakeStore? store})
      : _store = store ?? fakeStore,
        _listings = (store ?? fakeStore).listings,
        _orders = (store ?? fakeStore).orders;

  final FakeStore _store;
  final List<Listing> _listings;
  final List<Order> _orders;

  @override
  Future<String> checkout({
    required List<String> listingIds,
    required String addressId,
    required CardInput card,
  }) async {
    await Future.delayed(fakeDelay);
    if (cardNumberError(card.number) != null ||
        expiryError(card.expiry) != null ||
        cvvError(card.cvv) != null) {
      throw ArgumentError('invalid card');
    }
    final me = _store.me;
    if (me.isBanned) throw BannedException();
    final ids = listingIds.toSet().toList();
    if (ids.isEmpty) throw ArgumentError('empty cart');

    final address = _store.addresses.firstWhere(
      (a) => a.id == addressId,
      orElse: () => throw NoAddressException(),
    );
    final targets = ids
        .map((id) => _listings.firstWhere(
              (l) => l.id == id,
              orElse: () => throw ListingsUnavailableException(),
            ))
        .toList();
    if (targets.any((l) => l.status != ListingStatus.active || l.sellerId == me.id)) {
      throw ListingsUnavailableException();
    }

    final orderId = 'o${DateTime.now().microsecondsSinceEpoch}';
    final order = Order(
      id: orderId,
      buyerId: me.id,
      total: targets.fold<double>(0, (sum, l) => sum + l.price),
      cardBrand: cardBrand(card.number),
      cardLast4: cardLast4(card.number),
      shipRecipientName: address.recipientName,
      shipPhone: address.phone,
      shipStreet: address.street,
      shipCity: address.city,
      shipPostalCode: address.postalCode,
      createdAt: DateTime.now(),
      items: [
        for (var i = 0; i < targets.length; i++)
          OrderItem(
            id: '${orderId}_i$i',
            listingId: targets[i].id,
            sellerId: targets[i].sellerId,
            title: targets[i].title,
            price: targets[i].price,
            imageUrl: targets[i].imageUrl,
            reviewed: false,
          ),
      ],
    );

    for (final listing in targets) {
      final index = _listings.indexWhere((l) => l.id == listing.id);
      _listings[index] = listingWithStatus(listing, ListingStatus.sold);
    }
    _orders.insert(0, order);
    return orderId;
  }

  @override
  Future<List<Order>> mine() async {
    await Future.delayed(fakeDelay);
    final buyerId = _store.me.id;
    final orders = _orders.where((o) => o.buyerId == buyerId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return orders;
  }

  @override
  Future<Order> getById(String id) async {
    await Future.delayed(fakeDelay);
    return _orders.firstWhere((o) => o.id == id);
  }
}
