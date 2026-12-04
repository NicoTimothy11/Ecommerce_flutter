import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// Loads one order by id. Read-only (Admin) when the route `extra` is `true`.
final orderDetailProvider = FutureProvider.family<Order, String>(
  (ref, id) => ref.watch(orderRepoProvider).getById(id),
);

class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({super.key});

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  String get _orderId => GoRouterState.of(context).pathParameters['id']!;
  bool get _readOnly => GoRouterState.of(context).extra == true;

  @override
  Widget build(BuildContext context) {
    final orderAsync = ref.watch(orderDetailProvider(_orderId));

    return Scaffold(
      appBar: AppBar(title: const Text('Order')),
      body: orderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$error'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ref.invalidate(orderDetailProvider(_orderId)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (order) => _OrderContent(
          order: order,
          readOnly: _readOnly,
          onReview: (item) => _openReviewSheet(order.id, item),
        ),
      ),
    );
  }

  Future<void> _openReviewSheet(String orderId, OrderItem item) async {
    final reviewRepo = ref.read(reviewRepoProvider);
    var stars = 3;
    String comment = '';
    String? starsError;

    await showModalBottomSheet<void>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setState) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Review seller',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final rating = index + 1;
                  return IconButton(
                    icon: Icon(
                      rating <= stars ? Icons.star : Icons.star_border,
                    ),
                    onPressed: () => setState(() => stars = rating),
                  );
                }),
              ),
              if (starsError != null)
                Text(
                  starsError!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              const SizedBox(height: 12),
              TextField(
                maxLength: 500,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Comment',
                  hintText: 'Tell the seller what you thought',
                ),
                onChanged: (value) => comment = value,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () async {
                      if (stars == 0) {
                        setState(() => starsError = 'Please select a rating');
                        return;
                      }
                      if (comment.length > 500) {
                        setState(() => starsError = 'Comment is too long');
                        return;
                      }
                      try {
                        await reviewRepo.submit(
                          orderItemId: item.id,
                          sellerId: item.sellerId,
                          rating: stars,
                          comment: comment,
                        );
                        if (!mounted) return;
                        ref.invalidate(orderDetailProvider(orderId));
                        if (context.mounted) Navigator.pop(context);
                      } catch (_) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Something went wrong')),
                        );
                      }
                    },
                    child: const Text('Submit'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderContent extends StatelessWidget {
  const _OrderContent({
    required this.order,
    required this.readOnly,
    required this.onReview,
  });

  final Order order;
  final bool readOnly;
  final void Function(OrderItem item) onReview;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Items', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...order.items.map(
            (item) => _OrderItemRow(
              item: item,
              readOnly: readOnly,
              onReview: onReview,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Shipping address',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(order.shipRecipientName),
          Text(order.shipPhone),
          Text(
            '${order.shipStreet}, ${order.shipCity} ${order.shipPostalCode}',
          ),
          const SizedBox(height: 24),
          Text('Payment', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('${order.cardBrand} •••• ${order.cardLast4}'),
          const SizedBox(height: 24),
          Text('Total', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            formatMoney(order.total),
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class _OrderItemRow extends StatelessWidget {
  const _OrderItemRow({
    required this.item,
    required this.readOnly,
    required this.onReview,
  });

  final OrderItem item;
  final bool readOnly;
  final void Function(OrderItem item) onReview;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: item.imageUrl != null
          ? Image.network(
              errorBuilder: (_, _, _) => const Icon(Icons.image_not_supported),

              item.imageUrl!,
              width: 48,
              height: 48,
              fit: BoxFit.cover,
            )
          : const Icon(Icons.image_not_supported),
      title: Text(item.title),
      subtitle: Text(formatMoney(item.price)),
      trailing: readOnly
          ? null
          : (item.reviewed
                ? const Text('Reviewed ✓')
                : TextButton(
                    onPressed: () => onReview(item),
                    child: const Text('Review seller'),
                  )),
    );
  }
}
