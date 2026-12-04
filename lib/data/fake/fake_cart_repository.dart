import '../models.dart';
import '../repositories.dart';
import 'mock_data.dart';

class FakeCartRepository implements CartRepository {
  FakeCartRepository({FakeStore? store}) : _items = (store ?? fakeStore).cartItems;

  final List<CartItem> _items;

  @override
  Future<List<CartItem>> items() async {
    await Future.delayed(fakeDelay);
    final sorted = List<CartItem>.of(_items)
      ..sort((a, b) => b.addedAt.compareTo(a.addedAt));
    return sorted;
  }

  @override
  Future<void> add(Listing listing) async {
    await Future.delayed(fakeDelay);
    if (_items.any((item) => item.listingId == listing.id)) return;
    _items.add(CartItem(
      listingId: listing.id,
      sellerId: listing.sellerId,
      title: listing.title,
      price: listing.price,
      imageUrl: listing.imageUrl,
      addedAt: DateTime.now(),
    ));
  }

  @override
  Future<void> remove(String listingId) async {
    await Future.delayed(fakeDelay);
    _items.removeWhere((item) => item.listingId == listingId);
  }

  @override
  Future<void> removeMany(List<String> listingIds) async {
    await Future.delayed(fakeDelay);
    _items.removeWhere((item) => listingIds.contains(item.listingId));
  }

  @override
  Future<void> clear() async {
    await Future.delayed(fakeDelay);
    _items.clear();
  }
}
