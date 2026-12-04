import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// Live listings for the ids currently in the cart, used to check each
/// item's status. Kept in this feature file (not providers.dart) per the plan.
final _cartListingsProvider =
    FutureProvider.family<List<Listing>, List<String>>(
      (ref, ids) => ref.watch(listingRepoProvider).byIds(ids),
    );

class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  // [_cartListingsProvider] keys providers by `argument` identity for lists, so
  // we keep one [List] instance while the cart contents are unchanged.
  // Otherwise every rebuild would re-subscribe and re-fetch `byIds`.
  List<String> _ids = const [];

  bool _sameIds(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _remove(CartItem item) async {
    await ref.read(cartRepoProvider).remove(item.listingId);
    if (!mounted) return;
    ref.invalidate(cartItemsProvider);
  }

  Widget _buildRow(
    BuildContext context,
    CartItem item,
    Map<String, ListingStatus> statuses,
  ) {
    final available = _isAvailable(item, statuses);

    Widget thumbnail;
    if (item.imageUrl != null) {
      thumbnail = Image.network(
        errorBuilder: (_, _, _) => const Icon(Icons.image_not_supported),

        item.imageUrl!,
        width: 56,
        height: 56,
        fit: BoxFit.cover,
      );
    } else {
      thumbnail = const Icon(Icons.image_not_supported);
    }

    return ListTile(
      leading: thumbnail,
      title: Text(item.title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(formatMoney(item.price)),
          if (!available)
            Text(
              'No longer available',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
        ],
      ),
      trailing: IconButton(
        icon: const Icon(Icons.delete),
        onPressed: () => _remove(item),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cartAsync = ref.watch(cartItemsProvider);

    return cartAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$error'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.invalidate(cartItemsProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Cart')),
            body: const Center(child: Text('Your cart is empty')),
          );
        }

        final ids = items.map((item) => item.listingId).toList();
        if (!_sameIds(_ids, ids)) _ids = ids;

        final listings = ref.watch(_cartListingsProvider(_ids)).value;
        final statuses = <String, ListingStatus>{};
        for (final listing in listings ?? <Listing>[]) {
          statuses[listing.id] = listing.status;
        }

        final activeItems = items
            .where((item) => _isAvailable(item, statuses))
            .toList();
        final total = activeItems.fold<double>(
          0,
          (sum, item) => sum + item.price,
        );
        final activeIds = activeItems.map((item) => item.listingId).toList();

        return Scaffold(
          appBar: AppBar(title: const Text('Cart')),
          body: ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return _buildRow(context, item, statuses);
            },
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Text(
                    'Total: ${formatMoney(total)}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: activeIds.isEmpty
                        ? null
                        : () => context.push('/checkout', extra: activeIds),
                    child: const Text('Checkout'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  bool _isAvailable(CartItem item, Map<String, ListingStatus> statuses) {
    final status = statuses[item.listingId];
    return status == null || status == ListingStatus.active;
  }
}
