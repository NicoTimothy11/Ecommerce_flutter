import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/card.dart';
import '../../core/format.dart';
import '../../data/exceptions.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// Live listings for the ids being checked out, used for the order summary.
/// Kept in this feature file (not providers.dart) per the plan.
final _checkoutListingsProvider =
    FutureProvider.family<List<Listing>, List<String>>(
      (ref, ids) => ref.watch(listingRepoProvider).byIds(ids),
    );

/// The signed-in user's addresses (default first). Local to this feature file.
final _addressesProvider = FutureProvider<List<Address>>(
  (ref) => ref.watch(addressRepoProvider).mine(),
);

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key, required this.listingIds});

  /// Listings being bought; passed in by the router (from the cart's `extra`).
  final List<String> listingIds;

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  late final List<String> _ids;

  final _formKey = GlobalKey<FormState>();
  final _numberController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvvController = TextEditingController();

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ids = widget.listingIds.toList();
    // Refetch addresses on entry. Deferred: providers can't be touched mid-build, and
    // GoRouterState.of(context) can't be read in initState at all (it threw here).
    Future.microtask(() => ref.invalidate(_addressesProvider));
  }

  @override
  void dispose() {
    _numberController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    super.dispose();
  }

  bool get _formValid =>
      cardNumberError(_numberController.text) == null &&
      expiryError(_expiryController.text) == null &&
      cvvError(_cvvController.text) == null;

  Address? _selectedAddress(List<Address> addresses) {
    if (addresses.isEmpty) return null;
    return addresses.firstWhere(
      (address) => address.isDefault,
      orElse: () => addresses.first,
    );
  }

  Future<void> _placeOrder() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    final selected = _selectedAddress(
      ref.read(_addressesProvider).value ?? <Address>[],
    );
    if (selected == null || selected.id == null) return;

    setState(() => _busy = true);
    try {
      final orderId = await ref
          .read(orderRepoProvider)
          .checkout(
            listingIds: _ids,
            addressId: selected.id!,
            card: CardInput(
              number: _numberController.text,
              expiry: _expiryController.text,
              cvv: _cvvController.text,
            ),
          );
      if (!mounted) return;
      await ref.read(cartRepoProvider).removeMany(_ids);
      ref.invalidate(cartItemsProvider);
      ref.invalidate(ordersProvider);
      ref.invalidate(browseProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Order placed')));
      if (!mounted) return;
      context.go('/orders');
      context.push('/orders/$orderId');
    } on ListingsUnavailableException {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          content: const Text(
            'Some items are no longer available. They were removed from your cart.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      ref.invalidate(cartItemsProvider);
      final listings = await ref.read(_checkoutListingsProvider(_ids).future);
      final unavailable = <String>[];
      for (final listing in listings) {
        if (listing.status != ListingStatus.active) {
          unavailable.add(listing.id);
        }
      }
      if (unavailable.isNotEmpty) {
        await ref.read(cartRepoProvider).removeMany(unavailable);
      }
      if (!mounted) return;
      context.go('/cart');
    } on NoAddressException {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please pick an address')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Something went wrong')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final listings = ref.watch(_checkoutListingsProvider(_ids));
    final addresses = ref.watch(_addressesProvider);

    return addresses.when(
      loading: _loadingView,
      error: (error, _) =>
          _errorView(error, () => ref.invalidate(_addressesProvider)),
      data: (addresses) => listings.when(
        loading: _loadingView,
        error: (error, _) => _errorView(
          error,
          () => ref.invalidate(_checkoutListingsProvider(_ids)),
        ),
        data: (listings) => Scaffold(
          appBar: AppBar(title: const Text('Checkout')),
          body: _buildBody(context, addresses, listings),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    List<Address> addresses,
    List<Listing> listings,
  ) {
    final selected = _selectedAddress(addresses);
    final total = listings.fold<double>(
      0,
      (sum, listing) => sum + listing.price,
    );
    final brand = _numberController.text.isNotEmpty
        ? cardBrand(_numberController.text)
        : '';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Address', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (addresses.isEmpty)
          FilledButton(
            onPressed: () async {
              await context.push('/addresses/edit');
              ref.invalidate(_addressesProvider);
            },
            child: const Text('Add an address'),
          )
        else
          ListTile(
            title: Text(selected!.label),
            subtitle: Text(
              '${selected.recipientName}\n'
              '${selected.street}, ${selected.city} ${selected.postalCode}',
            ),
          ),
        const SizedBox(height: 24),
        Text('Card', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _numberController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Card number',
                  suffixText: brand.isNotEmpty ? brand : null,
                  errorText: _numberController.text.isNotEmpty
                      ? cardNumberError(_numberController.text)
                      : null,
                ),
                validator: (value) => cardNumberError(value ?? ''),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _expiryController,
                keyboardType: TextInputType.number,
                inputFormatters: [_ExpiryFormatter()],
                decoration: InputDecoration(
                  labelText: 'Expiry',
                  hintText: 'MM/YY',
                  errorText: _expiryController.text.isNotEmpty
                      ? expiryError(_expiryController.text)
                      : null,
                ),
                validator: (value) => expiryError(value ?? ''),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _cvvController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'CVV',
                  hintText: '123',
                  errorText: _cvvController.text.isNotEmpty
                      ? cvvError(_cvvController.text)
                      : null,
                ),
                validator: (value) => cvvError(value ?? ''),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('Order summary', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ...listings.map((listing) {
          Widget thumbnail;
          if (listing.imageUrl != null) {
            thumbnail = Image.network(
              errorBuilder: (_, _, _) => const Icon(Icons.image_not_supported),

              listing.imageUrl!,
              width: 56,
              height: 56,
              fit: BoxFit.cover,
            );
          } else {
            thumbnail = const Icon(Icons.image_not_supported);
          }
          return ListTile(
            leading: thumbnail,
            title: Text(listing.title),
            subtitle: Text(formatMoney(listing.price)),
          );
        }),
        const Divider(),
        Row(
          children: [
            Text(
              'Total: ${formatMoney(total)}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Spacer(),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy || !_formValid || selected == null
              ? null
              : _placeOrder,
          child: const Text('Place order'),
        ),
      ],
    );
  }

  Widget _loadingView() => Scaffold(
    appBar: AppBar(title: const Text('Checkout')),
    body: const Center(child: CircularProgressIndicator()),
  );

  Widget _errorView(Object error, VoidCallback onRetry) => Scaffold(
    appBar: AppBar(title: const Text('Checkout')),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$error'),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    ),
  );
}

/// The number keypad has no '/', so type digits only and insert it after the month.
class _ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue next,
  ) {
    var d = next.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > 4) d = d.substring(0, 4);
    final text = d.length > 2 ? '${d.substring(0, 2)}/${d.substring(2)}' : d;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
