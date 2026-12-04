import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// Admin panel: Listings / Orders / Users tabs.
/// Visible only to admins (`profileProvider.role == Role.admin`). Route `/admin`.
final _adminListingsProvider = FutureProvider<List<Listing>>(
  (ref) => ref.read(adminRepoProvider).allListings(),
);
final _adminOrdersProvider = FutureProvider<List<Order>>(
  (ref) => ref.read(adminRepoProvider).allOrders(),
);
final _adminUsersProvider = FutureProvider<List<Profile>>(
  (ref) => ref.read(adminRepoProvider).allProfiles(),
);

/// The admin screen. Non-admins see "Admin access only".
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileProvider);

    return profileAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$error'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.invalidate(profileProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (profile) {
        if (profile == null) {
          return const SizedBox.shrink();
        }
        if (profile.role != Role.admin) {
          return const Center(child: Text('Admin access only'));
        }
        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(title: const Text('Admin')),
            body: Column(
              children: [
                const TabBar(
                  tabs: [
                    Tab(text: 'Listings'),
                    Tab(text: 'Orders'),
                    Tab(text: 'Users'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _AdminListingsTab(),
                      _AdminOrdersTab(),
                      _AdminUsersTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AdminListingsTab extends ConsumerWidget {
  const _AdminListingsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listingsAsync = ref.watch(_adminListingsProvider);

    return listingsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$error'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.invalidate(_adminListingsProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (listings) {
        if (listings.isEmpty) {
          return const Center(child: Text('No listings.'));
        }
        return ListView.builder(
          itemCount: listings.length,
          itemBuilder: (context, index) {
            final listing = listings[index];
            return ListTile(
              leading: CircleAvatar(
                radius: 24,
                backgroundImage: listing.imageUrl != null
                    ? NetworkImage(listing.imageUrl!)
                    : null,
                child: listing.imageUrl == null
                    ? const Icon(Icons.image_not_supported)
                    : null,
              ),
              title: Text(listing.title),
              subtitle: Text(formatMoney(listing.price)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Chip(
                    label: Text(listing.status.name),
                    visualDensity: VisualDensity.compact,
                    labelStyle: const TextStyle(fontSize: 11),
                  ),
                  if (listing.status == ListingStatus.active)
                    TextButton(
                      onPressed: () => _removeListing(context, ref, listing),
                      child: const Text('Remove'),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

Future<void> _removeListing(
  BuildContext context,
  WidgetRef ref,
  Listing listing,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Remove this listing?'),
      content: Text('${listing.title} will be marked as removed.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await ref.read(listingRepoProvider).remove(listing.id);
  if (!context.mounted) return;
  ref.invalidate(_adminListingsProvider);
}

class _AdminOrdersTab extends ConsumerWidget {
  const _AdminOrdersTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(_adminOrdersProvider);

    return ordersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$error'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.invalidate(_adminOrdersProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (orders) {
        if (orders.isEmpty) {
          return const Center(child: Text('No orders.'));
        }
        return ListView.builder(
          itemCount: orders.length,
          itemBuilder: (context, index) {
            final order = orders[index];
            return ListTile(
              leading: const Icon(Icons.receipt_long),
              title: Text(_orderDate(order.createdAt)),
              subtitle: Text(
                '${order.items.length} items · ${formatMoney(order.total)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/orders/${order.id}', extra: true),
            );
          },
        );
      },
    );
  }
}

class _AdminUsersTab extends ConsumerWidget {
  const _AdminUsersTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profilesAsync = ref.watch(_adminUsersProvider);

    return profilesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$error'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.invalidate(_adminUsersProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (profiles) {
        if (profiles.isEmpty) {
          return const Center(child: Text('No users.'));
        }
        return ListView.builder(
          itemCount: profiles.length,
          itemBuilder: (context, index) {
            final profile = profiles[index];
            return ListTile(
              leading: CircleAvatar(
                radius: 24,
                backgroundImage: profile.avatarUrl != null
                    ? NetworkImage(profile.avatarUrl!)
                    : null,
                child: profile.avatarUrl == null
                    ? const Icon(Icons.person)
                    : null,
              ),
              title: Text(profile.displayName),
              subtitle: Text(profile.role.name),
              trailing: profile.role == Role.admin
                  ? null
                  : Switch(
                      value: profile.isBanned,
                      onChanged: (banned) async {
                        await ref
                            .read(adminRepoProvider)
                            .setBanned(profile.id, banned);
                        ref.invalidate(_adminUsersProvider);
                      },
                    ),
            );
          },
        );
      },
    );
  }
}

String _orderDate(DateTime createdAt) {
  final local = createdAt.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
}
