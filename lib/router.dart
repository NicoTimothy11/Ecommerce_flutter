import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/models.dart';
import '../data/providers.dart';
import '../features/addresses/address_form_screen.dart';
import '../features/addresses/addresses_screen.dart';
import '../features/admin/admin_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/cart/cart_screen.dart';
import '../features/checkout/checkout_screen.dart';
import '../features/home/home_screen.dart';
import '../features/listing/listing_detail_screen.dart';
import '../features/orders/order_detail_screen.dart';
import '../features/orders/orders_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/sell/sell_screen.dart';
import '../features/seller/seller_screen.dart';

/// Built once: rebuilding the GoRouter on every profile emission (token refresh,
/// profile edit...) reset navigation to '/', so the router listens to the profile
/// via refreshListenable and reads it inside redirect instead.
final goRouterProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(profileProvider, (_, _) => refresh.value++);

  final branches = <StatefulShellBranch>[
    StatefulShellBranch(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        GoRoute(
          path: '/listing/:id',
          builder: (context, state) => const ListingDetailScreen(),
        ),
        GoRoute(
          path: '/seller/:id',
          builder: (context, state) => const SellerScreen(),
        ),
      ],
    ),
    StatefulShellBranch(
      routes: [
        GoRoute(path: '/sell', builder: (context, state) => const SellScreen()),
      ],
    ),
    StatefulShellBranch(
      routes: [
        GoRoute(path: '/cart', builder: (context, state) => const CartScreen()),
        GoRoute(
          path: '/checkout',
          // 'extra' is lost on a cold restart; send those users back to the cart.
          redirect: (_, state) => state.extra is List ? null : '/cart',
          builder: (context, state) =>
              CheckoutScreen(listingIds: (state.extra as List).cast<String>()),
        ),
      ],
    ),
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfileScreen(),
        ),
        GoRoute(
          path: '/addresses',
          builder: (context, state) => const AddressesScreen(),
        ),
        GoRoute(
          path: '/addresses/edit',
          builder: (context, state) =>
              AddressFormScreen(address: state.extra as Address?),
        ),
        GoRoute(
          path: '/orders',
          builder: (context, state) => const OrdersScreen(),
        ),
        GoRoute(
          path: '/orders/:id',
          builder: (context, state) => const OrderDetailScreen(),
        ),
      ],
    ),
    // Always present; non-admins are redirected away and don't get a tab.
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: '/admin',
          builder: (context, state) => const AdminScreen(),
        ),
      ],
    ),
  ];

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) {
      // Stay where we are until the profile has loaded.
      final profileAsync = ref.read(profileProvider);
      if (profileAsync.isLoading || profileAsync.hasError) return null;

      final current = profileAsync.value;
      if (current == null) {
        return state.matchedLocation == '/login' ? null : '/login';
      }
      if (state.matchedLocation == '/login') return '/';
      if (state.matchedLocation.startsWith('/admin') &&
          current.role != Role.admin) {
        return '/';
      }
      if (current.isBanned && state.matchedLocation != '/login') {
        scheduleMicrotask(() {
          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Your account is suspended'),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    ref.read(authRepoProvider).signOut();
                  },
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        });
        return null;
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            _AppShell(navigationShell: navigationShell),
        branches: branches,
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

/// App shell with the bottom [NavigationBar] mirroring the shell branches.
class _AppShell extends ConsumerWidget {
  const _AppShell({required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(profileProvider).value?.role == Role.admin;
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        // Re-tapping the current tab pops back to that tab's root.
        onDestinationSelected: (int index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          const NavigationDestination(icon: Icon(Icons.sell), label: 'Sell'),
          const NavigationDestination(
            icon: Icon(Icons.shopping_cart),
            label: 'Cart',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person),
            label: 'Profile',
          ),
          if (isAdmin)
            const NavigationDestination(
              icon: Icon(Icons.admin_panel_settings),
              label: 'Admin',
            ),
        ],
      ),
    );
  }
}
