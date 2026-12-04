import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../home/home_screen.dart' show recentlyViewedProvider;

final listingDetailProvider = FutureProvider.family<Listing, String>(
  (ref, id) => ref.watch(listingRepoProvider).getById(id),
);

final sellerRatingProvider = FutureProvider.family<SellerRating, String>(
  (ref, sellerId) => ref.watch(reviewRepoProvider).ratingFor(sellerId),
);

class ListingDetailScreen extends ConsumerStatefulWidget {
  const ListingDetailScreen({super.key});

  @override
  ConsumerState<ListingDetailScreen> createState() =>
      _ListingDetailScreenState();
}

class _ListingDetailScreenState extends ConsumerState<ListingDetailScreen> {
  final Set<String> _viewedIds = <String>{};

  Future<void> _addToCart(Listing listing) async {
    try {
      await ref.read(cartRepoProvider).add(listing);
      ref.invalidate(cartItemsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Added to cart')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Something went wrong')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = GoRouterState.of(context).pathParameters['id']!;
    final listingAsync = ref.watch(listingDetailProvider(id));

    ref.listen(listingDetailProvider(id), (previous, next) {
      final listing = next.value;
      if (listing != null && _viewedIds.add(listing.id)) {
        ref.read(listingRepoProvider).markViewed(listing).then((_) {
          ref.invalidate(recentlyViewedProvider);
        });
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Listing')),
      body: listingAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$error'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ref.invalidate(listingDetailProvider(id)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (listing) =>
            _ListingContent(listing: listing, onAddToCart: _addToCart),
      ),
    );
  }
}

class _ListingContent extends ConsumerWidget {
  const _ListingContent({required this.listing, required this.onAddToCart});

  final Listing listing;
  final Future<void> Function(Listing listing) onAddToCart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value;
    final cart = ref.watch(cartItemsProvider).value;
    final rating = ref.watch(sellerRatingProvider(listing.sellerId)).value;

    final Widget footer;
    if (profile?.id == listing.sellerId) {
      footer = const Text('This is your listing', textAlign: TextAlign.center);
    } else if (listing.status != ListingStatus.active) {
      footer = SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: null,
          child: const Text('No longer available'),
        ),
      );
    } else if (cart?.any((item) => item.listingId == listing.id) ?? false) {
      footer = SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () => context.go('/cart'),
          child: const Text('In cart'),
        ),
      );
    } else {
      footer = SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () => onAddToCart(listing),
          child: const Text('Add to cart'),
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 240,
                  width: double.infinity,
                  child: listing.imageUrl != null
                      ? Image.network(
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.image_not_supported),
                          listing.imageUrl!,
                          fit: BoxFit.cover,
                        )
                      : const Center(
                          child: Icon(Icons.image_not_supported, size: 64),
                        ),
                ),
                const SizedBox(height: 16),
                Text(
                  listing.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  formatMoney(listing.price),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text('Condition: ${listing.condition.name}'),
                Text('Category: ${listing.category.name}'),
                const SizedBox(height: 12),
                Text(listing.description),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundImage: listing.sellerAvatarUrl != null
                        ? NetworkImage(listing.sellerAvatarUrl!)
                        : null,
                    child: listing.sellerAvatarUrl == null
                        ? const Icon(Icons.person)
                        : null,
                  ),
                  title: Text(listing.sellerName),
                  subtitle: Text(
                    '★ ${(rating?.average ?? 0).toStringAsFixed(1)} (${rating?.count ?? 0})',
                  ),
                  onTap: () => context.push('/seller/${listing.sellerId}'),
                ),
              ],
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.all(16), child: footer),
      ],
    );
  }
}
