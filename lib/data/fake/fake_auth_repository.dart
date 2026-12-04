import 'dart:async';

import '../models.dart';
import '../repositories.dart';
import 'mock_data.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({FakeStore? store})
      : _store = store ?? fakeStore,
        _profile = (store ?? fakeStore).me {
    _controller = StreamController<Profile?>.broadcast(
      onListen: () async {
        await Future.delayed(fakeDelay);
        if (!_controller.isClosed) _controller.add(_profile);
      },
    );
  }

  final FakeStore _store;
  Profile? _profile;
  late final StreamController<Profile?> _controller;

  @override
  Stream<Profile?> watchProfile() => _controller.stream;

  @override
  Future<void> signInWithGoogle() async {
    await Future.delayed(fakeDelay);
    _profile = _store.me;
    _controller.add(_profile);
  }

  @override
  Future<void> signOut() async {
    await Future.delayed(fakeDelay);
    _profile = null;
    _controller.add(null);
    _store.cartItems.clear();
  }

  @override
  Future<void> updateDisplayName(String name) async {
    await Future.delayed(fakeDelay);
    final current = _profile;
    if (current == null) return;
    final updated = Profile(
      id: current.id,
      displayName: name,
      avatarUrl: current.avatarUrl,
      role: current.role,
      isBanned: current.isBanned,
    );
    final index = _store.profiles.indexWhere((p) => p.id == current.id);
    if (index >= 0) _store.profiles[index] = updated;
    _profile = updated;
    _controller.add(_profile);
  }
}
