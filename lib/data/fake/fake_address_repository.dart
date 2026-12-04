import '../models.dart';
import '../repositories.dart';
import 'mock_data.dart';

class FakeAddressRepository implements AddressRepository {
  FakeAddressRepository({FakeStore? store}) : _addresses = (store ?? fakeStore).addresses;

  final List<Address> _addresses;

  @override
  Future<List<Address>> mine() async {
    await Future.delayed(fakeDelay);
    final sorted = List<Address>.of(_addresses)
      ..sort((a, b) => a.isDefault == b.isDefault ? 0 : (a.isDefault ? -1 : 1));
    return sorted;
  }

  @override
  Future<Address> save(Address address) async {
    await Future.delayed(fakeDelay);
    final saved = address.id == null
        ? Address(
            id: 'addr${DateTime.now().microsecondsSinceEpoch}',
            label: address.label,
            recipientName: address.recipientName,
            phone: address.phone,
            street: address.street,
            city: address.city,
            postalCode: address.postalCode,
            isDefault: _addresses.isEmpty,
          )
        : Address(
            id: address.id,
            label: address.label,
            recipientName: address.recipientName,
            phone: address.phone,
            street: address.street,
            city: address.city,
            postalCode: address.postalCode,
            isDefault: _addresses.firstWhere((a) => a.id == address.id).isDefault,
          );
    final index = _addresses.indexWhere((a) => a.id == saved.id);
    if (index < 0) {
      _addresses.add(saved);
    } else {
      _addresses[index] = saved;
    }
    return saved;
  }

  @override
  Future<void> delete(String id) async {
    await Future.delayed(fakeDelay);
    final index = _addresses.indexWhere((a) => a.id == id);
    if (index < 0) return;
    final wasDefault = _addresses[index].isDefault;
    _addresses.removeAt(index);
    if (wasDefault && _addresses.isNotEmpty) {
      await setDefault(_addresses.first.id!);
    }
  }

  @override
  Future<void> setDefault(String id) async {
    await Future.delayed(fakeDelay);
    for (var i = 0; i < _addresses.length; i++) {
      final address = _addresses[i];
      if (address.isDefault == (address.id == id)) continue;
      _addresses[i] = Address(
        id: address.id,
        label: address.label,
        recipientName: address.recipientName,
        phone: address.phone,
        street: address.street,
        city: address.city,
        postalCode: address.postalCode,
        isDefault: address.id == id,
      );
    }
  }
}
