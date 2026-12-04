import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// Seller page: header (avatar, name, rating) plus Listings/Reviews tabs.
/// Reached via `/seller/:id`; the id is read from the route path parameters.
final _sellerHeaderProvider = FutureProvider.family<_SellerHeaderData, String>((
  ref,
  id,
) async {
  final profiles = await ref.read(adminRepoProvider).allProfiles();
  final profile = profiles.where((p) => p.id == id).firstOrNull;
  final rating = await ref.read(reviewRepoProvider).ratingFor(id);
  return _SellerHeaderData(profile: profile, rating: rating);
});

class _SellerHeaderData {
  final Profile? profile;
  final SellerRating rating;

  const _SellerHeaderData({required this.profile, required this.rating});
}

final _sellerListingsProvider = FutureProvider.family<List<Listing>, String>(
  (ref, id) => ref.read(listingRepoProvider).bySeller(id, activeOnly: true),
);

final _sellerReviewsProvider = FutureProvider.family<List<Review>, String>(
  (ref, id) => ref.read(reviewRepoProvider).forSeller(id),
);

/// The seller page. The id comes from `pathParameters['id']`.
class SellerScreen extends ConsumerWidget {
  const SellerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sellerId = GoRouterState.of(context).pathParameters['id']!;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(title: const Text('Seller')),
        body: Column(
          children: [
            _SellerHeader(sellerId: sellerId),
            const TabBar(
              tabs: [
                Tab(text: 'Listings'),
                Tab(text: 'Reviews'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _SellerListingsTab(sellerId: sellerId),
                  _SellerReviewsTab(sellerId: sellerId),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SellerHeader extends ConsumerWidget {
  const _SellerHeader({required this.sellerId});

  final String sellerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final headerAsync = ref.watch(_sellerHeaderProvider(sellerId));

    return headerAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$error'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.invalidate(_sellerHeaderProvider(sellerId)),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (header) {
        final profile = header.profile;
        final avatarUrl = profile?.avatarUrl;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: CircleAvatar(
                radius: 24,
                backgroundImage: avatarUrl != null
                    ? NetworkImage(avatarUrl)
                    : null,
                child: avatarUrl == null ? const Icon(Icons.person) : null,
              ),
              title: Text(profile?.displayName ?? sellerId),
              subtitle: Text(
                '★ ${header.rating.average.toStringAsFixed(1)} (${header.rating.count} reviews)',
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SellerListingsTab extends ConsumerWidget {
  const _SellerListingsTab({required this.sellerId});

  final String sellerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listingsAsync = ref.watch(_sellerListingsProvider(sellerId));

    return listingsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$error'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () =>
                  ref.invalidate(_sellerListingsProvider(sellerId)),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (listings) {
        if (listings.isEmpty) {
          return const Center(child: Text('No active listings.'));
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
              trailing: const Chip(
                label: Text('Active'),
                visualDensity: VisualDensity.compact,
                labelStyle: TextStyle(fontSize: 11),
              ),
            );
          },
        );
      },
    );
  }
}

class _SellerReviewsTab extends ConsumerWidget {
  const _SellerReviewsTab({required this.sellerId});

  final String sellerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsAsync = ref.watch(_sellerReviewsProvider(sellerId));

    return reviewsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$error'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.invalidate(_sellerReviewsProvider(sellerId)),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (reviews) {
        if (reviews.isEmpty) {
          return const Center(child: Text('No reviews yet.'));
        }
        return ListView.builder(
          itemCount: reviews.length,
          itemBuilder: (context, index) {
            final review = reviews[index];
            return ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(review.reviewerName),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(5, (index) {
                      final star = index + 1;
                      return Icon(
                        star <= review.rating ? Icons.star : Icons.star_border,
                        size: 16,
                      );
                    }),
                  ),
                  const SizedBox(height: 4),
                  Text(review.comment),
                  Text(
                    _reviewDate(review.createdAt),
                    style: const TextStyle(fontSize: 12),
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

String _reviewDate(DateTime createdAt) {
  final local = createdAt.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
}
