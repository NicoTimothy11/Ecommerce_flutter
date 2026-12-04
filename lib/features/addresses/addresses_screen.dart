import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/providers.dart';

/// My saved addresses (default first). Bottom-nav tab at /addresses.
///
/// The add/edit form lives at /addresses/edit (extra: Address?). All
/// navigation is by string path; the router is wired up by the router task.
final _addressesProvider = FutureProvider<List<Address>>(
  (ref) => ref.watch(addressRepoProvider).mine(),
);

class AddressesScreen extends ConsumerStatefulWidget {
  const AddressesScreen({super.key});

  @override
  ConsumerState<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends ConsumerState<AddressesScreen> {
  Future<void> _delete(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this address?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(addressRepoProvider).delete(id);
    if (!mounted) return;
    ref.invalidate(_addressesProvider);
  }

  Future<void> _setDefault(String id) async {
    await ref.read(addressRepoProvider).setDefault(id);
    if (!mounted) return;
    ref.invalidate(_addressesProvider);
  }

  Future<void> _edit(Address? address) async {
    // go() returns void in go_router 18, so use push() to learn when the form
    // pops; invalidate only when it saved (`true`) so the list rebuilds on return.
    final result = await context.push('/addresses/edit', extra: address);
    if (!mounted) return;
    if (result == true) {
      ref.invalidate(_addressesProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final addresses = ref.watch(_addressesProvider);

    return addresses.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$error'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.invalidate(_addressesProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (addresses) {
        if (addresses.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Addresses')),
            body: const Center(child: Text('No saved addresses')),
            floatingActionButton: _addButton(),
          );
        }

        return Scaffold(
          appBar: AppBar(title: const Text('Addresses')),
          body: ListView.builder(
            itemCount: addresses.length,
            itemBuilder: (context, index) {
              final address = addresses[index];
              return _AddressRow(
                address: address,
                onEdit: _edit,
                onSetDefault: _setDefault,
                onDelete: _delete,
              );
            },
          ),
          floatingActionButton: _addButton(),
        );
      },
    );
  }

  Widget _addButton() => FloatingActionButton(
    onPressed: () => _edit(null),
    tooltip: 'Add address',
    child: const Icon(Icons.add),
  );
}

class _AddressRow extends StatelessWidget {
  const _AddressRow({
    required this.address,
    required this.onEdit,
    required this.onSetDefault,
    required this.onDelete,
  });

  final Address address;
  final void Function(Address address) onEdit;
  final Future<void> Function(String id) onSetDefault;
  final Future<void> Function(String id) onDelete;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(address.label),
      subtitle: Text(
        '${address.recipientName}\n'
        '${address.street}, ${address.city} ${address.postalCode}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (address.isDefault) const Chip(label: Text('Default')),
          PopupMenuButton<String>(
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(
                value: 'set_default',
                child: Text('Set as default'),
              ),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
            onSelected: (choice) async {
              switch (choice) {
                case 'edit':
                  onEdit(address);
                case 'set_default':
                  final id = address.id;
                  if (id != null) await onSetDefault(id);
                case 'delete':
                  final id = address.id;
                  if (id != null) await onDelete(id);
              }
            },
          ),
        ],
      ),
    );
  }
}
