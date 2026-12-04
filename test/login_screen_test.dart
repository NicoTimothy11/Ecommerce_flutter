import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ecommerce_flutter/data/models.dart';
import 'package:ecommerce_flutter/data/providers.dart';
import 'package:ecommerce_flutter/data/repositories.dart';
import 'package:ecommerce_flutter/features/auth/login_screen.dart';

class _ThrowingAuthRepo implements AuthRepository {
  @override
  Stream<Profile?> watchProfile() => const Stream.empty();

  @override
  Future<void> signInWithGoogle() async => throw Exception('sign-in failed');

  @override
  Future<void> signOut() async {}

  @override
  Future<void> updateDisplayName(String name) async {}
}

void main() {
  testWidgets('shows a SnackBar when Google sign-in fails', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepoProvider.overrideWithValue(_ThrowingAuthRepo())],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.pump();

    expect(find.byType(SnackBar), findsOneWidget);
  });
}
