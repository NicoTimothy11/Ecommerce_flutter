import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ecommerce_flutter/router.dart';

/// Minimal smoke test: the app must construct without crashing.
/// Per-screen behavior is covered by the per-screen tests.
void main() {
  testWidgets('app constructs without crashing', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: _AppUnderTest()),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}

class _AppUnderTest extends ConsumerWidget {
  const _AppUnderTest();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(routerConfig: ref.watch(goRouterProvider));
  }
}
