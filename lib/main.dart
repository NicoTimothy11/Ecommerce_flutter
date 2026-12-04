import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';

void main() {
  // BE: Supabase.initialize(...) — Supabase config and initialization are
  // owned by the backend. Do not fabricate config or call Supabase from here.
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      routerConfig: ref.watch(goRouterProvider),
      theme: ThemeData(colorSchemeSeed: Colors.deepPurple),
    );
  }
}
