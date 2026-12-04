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

/// The go_router configuration, rebuilt from [profileProvider] so the shell
/// branches and redirects recompute whenever the profile loads or changes.
final goRouterProvider = Provider<GoRouter>((ref) {
  final profileAsync = ref.watch(profileProvider);
  final profile =
      profileAsync.isLoading || profileAsync.hasError ? null : profileAsync.value;
  final isAdmin = profile?.role == Role.admin;

  final branches = <StatefulShellBranch>[
    StatefulShellBranch(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        GoRoute(path: '/listing/:id', builder: (context, state) => const ListingDetailScreen()),
        GoRoute(path: '/seller/:id', builder: (context, state) => const SellerScreen()),
      ],
    ),
    StatefulShellBranch(
      routes: [GoRoute(path: '/sell', builder: (context, state) => const SellScreen())],
    ),
    StatefulShellBranch(
      routes: [
        GoRoute(path: '/cart', builder: (context, state) => const CartScreen()),
        GoRoute(path: '/checkout', builder: (context, state) => const CheckoutScreen()),
      ],
    ),
    StatefulShellBranch(
      routes: [
        GoRoute(path: '/profile', builder: (context, state) => const ProfileScreen()),
        GoRoute(path: '/addresses', builder: (context, state) => const AddressesScreen()),
        GoRoute(path: '/addresses/edit', builder: (context, state) => const AddressFormScreen()),
        GoRoute(path: '/orders', builder: (context, state) => const OrdersScreen()),
        GoRoute(path: '/orders/:id', builder: (context, state) => const OrderDetailScreen()),
      ],
    ),
    if (isAdmin)
      StatefulShellBranch(
        routes: [GoRoute(path: '/admin', builder: (context, state) => const AdminScreen())],
      ),
  ];

  return GoRouter(
    initialLocation: '/',
    redirect: (BuildContext context, GoRouterState state) {
      // Stay where we are until the profile has loaded.
      if (profileAsync.isLoading || profileAsync.hasError) return null;

      final current = profileAsync.value;
      if (current == null) {
        return state.matchedLocation == '/login' ? null : '/login';
      }
      if (state.matchedLocation == '/login') return '/';
      if (state.matchedLocation.startsWith('/admin') && current.role != Role.admin) {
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
});

/// App shell with the bottom [NavigationBar] mirroring the shell branches.
class _AppShell extends StatelessWidget {
  const _AppShell({required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final branches = navigationShell.route.branches;
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (int index) => navigationShell.goBranch(index),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          const NavigationDestination(icon: Icon(Icons.sell), label: 'Sell'),
          const NavigationDestination(
            icon: Icon(Icons.shopping_cart),
            label: 'Cart',
          ),
          const NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
          if (branches.length == 5)
            const NavigationDestination(
              icon: Icon(Icons.admin_panel_settings),
              label: 'Admin',
            ),
        ],
      ),
    );
  }
}
