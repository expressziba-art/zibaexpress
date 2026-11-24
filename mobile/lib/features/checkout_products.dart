import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/store.dart';
import '../core/strings.dart';
import '../core/currency_text.dart';
import '../main.dart' show money, reportError;

class CheckoutProducts extends ConsumerStatefulWidget {
  const CheckoutProducts({super.key, this.enabled = true, this.onBusy});
  final bool enabled;
  final ValueChanged<bool>? onBusy;
  @override
  ConsumerState<CheckoutProducts> createState() => _CheckoutProductsState();
}

class _CheckoutProductsState extends ConsumerState<CheckoutProducts> {
  bool saving = false;
  Future<void> change(Product product, int quantity, String language) async {
    if (saving || !widget.enabled) return;
    setState(() => saving = true);
    widget.onBusy?.call(true);
    try {
      await ref.read(cartProvider.notifier).change(product, quantity);
    } catch (_) {
      if (mounted) reportError(context, language);
    } finally {
      if (mounted) {
        setState(() => saving = false);
        widget.onBusy?.call(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final l = ref.watch(localeProvider);
    final enabled = widget.enabled && !saving;
    return Column(
      children: [
        for (final entry in cart.values)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: entry.$1.image.isEmpty
                          ? const Icon(Icons.shopping_bag_outlined, size: 36)
                          : Image.network(
                              entry.$1.image,
                              fit: BoxFit.cover,
                              errorBuilder: (_, error, stack) => const Icon(
                                Icons.image_not_supported_outlined,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          localized(entry.$1.name, l),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        CurrencyText(money(entry.$1.price * entry.$2, l)),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            IconButton(
                              tooltip: tr(l, 'decrease'),
                              onPressed: enabled && entry.$2 > 1
                                  ? () => change(entry.$1, entry.$2 - 1, l)
                                  : null,
                              icon: const Icon(Icons.remove),
                            ),
                            Text(
                              '${entry.$2}',
                              semanticsLabel:
                                  '${tr(l, 'quantity')}: ${entry.$2}',
                            ),
                            IconButton(
                              tooltip: tr(l, 'increase'),
                              onPressed:
                                  enabled &&
                                      entry.$2 < entry.$1.stock &&
                                      entry.$2 < 99
                                  ? () => change(entry.$1, entry.$2 + 1, l)
                                  : null,
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
