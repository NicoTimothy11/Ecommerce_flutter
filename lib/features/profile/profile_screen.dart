import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// My profile: avatar/name header, settings tiles, and the My Listings section.
/// Bottom-nav tab at /profile. All navigation is by string path.
final _myListingsProvider =
    FutureProvider.family<List<Listing>, String>((ref, sellerId) async {
  return ref.watch(listingRepoProvider).bySeller(sellerId, activeOnly: false);
});

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  Future<void> _editDisplayName(Profile profile) async {
    final controller = TextEditingController(text: profile.displayName);
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit display name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Display name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted || newName == null) return;
    await ref.read(authRepoProvider).updateDisplayName(newName);
    if (!mounted) return;
    ref.invalidate(profileProvider);
  }

  Future<void> _removeListing(Profile profile, Listing listing) async {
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
    if (confirmed != true || !mounted) return;
    await ref.read(listingRepoProvider).remove(listing.id);
    if (!mounted) return;
    ref.invalidate(_myListingsProvider(profile.id));
    ref.invalidate(browseProvider);
  }

  Future<void> _signOut() async {
    await ref.read(authRepoProvider).signOut();
    if (!mounted) return;
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: profileAsync.when(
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
            return ListView(
              children: [
                ListTile(
                  leading: const Icon(Icons.login),
                  title: const Text('Sign in'),
                  subtitle: const Text('No profile yet'),
                  onTap: () => context.go('/login'),
                ),
              ],
            );
          }

          final listingsAsync = ref.watch(_myListingsProvider(profile.id));

          return ListView(
            children: [
              ListTile(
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
                trailing: IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: () => _editDisplayName(profile),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.receipt_long),
                title: const Text('My Orders'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/orders'),
              ),
              ListTile(
                leading: const Icon(Icons.location_on),
                title: const Text('My Addresses'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/addresses'),
              ),
              ListTile(
                leading: const Icon(Icons.rate_review),
                title: const Text('Reviews about me'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/seller/${profile.id}'),
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Sign out'),
                onTap: _signOut,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                child: Text(
                  'My Listings',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              listingsAsync.when(
                loading: () => const SizedBox(
                  height: 150,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$error'),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () =>
                            ref.invalidate(_myListingsProvider(profile.id)),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
                data: (listings) {
                  if (listings.isEmpty) {
                    return const Center(child: Text('You have no listings yet.'));
                  }

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: listings.map((listing) {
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
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 20),
                                tooltip: 'Remove',
                                onPressed: () =>
                                    _removeListing(profile, listing),
                              ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
