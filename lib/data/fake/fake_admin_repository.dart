import '../models.dart';
import '../repositories.dart';
import 'mock_data.dart';

class FakeAdminRepository implements AdminRepository {
  FakeAdminRepository({FakeStore? store})
      : _profiles = (store ?? fakeStore).profiles,
        _listings = (store ?? fakeStore).listings,
        _orders = (store ?? fakeStore).orders;

  final List<Profile> _profiles;
  final List<Listing> _listings;
  final List<Order> _orders;

  @override
  Future<List<Listing>> allListings() async {
    await Future.delayed(fakeDelay);
    final listings = List<Listing>.of(_listings)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return listings.take(200).toList();
  }

  @override
  Future<List<Order>> allOrders() async {
    await Future.delayed(fakeDelay);
    final orders = List<Order>.of(_orders)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return orders;
  }

  @override
  Future<List<Profile>> allProfiles() async {
    await Future.delayed(fakeDelay);
    final profiles = List<Profile>.of(_profiles)
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
    return profiles;
  }

  @override
  Future<void> setBanned(String userId, bool banned) async {
    await Future.delayed(fakeDelay);
    final index = _profiles.indexWhere((p) => p.id == userId);
    if (index < 0) return;
    final profile = _profiles[index];
    if (profile.role == Role.admin) return;
    _profiles[index] = Profile(
      id: profile.id,
      displayName: profile.displayName,
      avatarUrl: profile.avatarUrl,
      role: profile.role,
      isBanned: banned,
    );
  }
}
