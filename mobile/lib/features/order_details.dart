import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/store.dart';
import '../core/strings.dart';
import 'order_receipt.dart';

final customerOrderProvider = FutureProvider.autoDispose.family<Json?, String>((
  ref,
  id,
) async {
  ref.watch(sessionProvider);
  final user = db.auth.currentUser;
  if (user == null) return null;
  return await db
      .from('orders')
      .select(
        '*,order_status_history(*),order_items(*),return_requests(*),order_packages(*)',
      )
      .eq('id', id)
      .eq('user_id', user.id)
      .maybeSingle()
      .timeout(const Duration(seconds: 15));
});

class CustomerOrderScreen extends ConsumerWidget {
  final String id;
  const CustomerOrderScreen({super.key, required this.id});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(localeProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(l, 'orderDetails')),
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const BackButtonIcon(),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/account'),
        ),
        actions: [
          IconButton(
            tooltip: tr(l, 'refreshOrders'),
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(customerOrderProvider(id)),
          ),
        ],
      ),
      body: ref
          .watch(customerOrderProvider(id))
          .when(
            skipLoadingOnRefresh: true,
            data: (order) => order == null
                ? Center(child: Text(tr(l, 'orderNotAvailable')))
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(customerOrderProvider(id));
                      await ref.read(customerOrderProvider(id).future);
                    },
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 900),
                            child: OrderReceipt(order: order, language: l),
                          ),
                        ),
                      ],
                    ),
                  ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, s) => Center(
              child: TextButton.icon(
                icon: const Icon(Icons.refresh),
                onPressed: () => ref.invalidate(customerOrderProvider(id)),
                label: Text(tr(l, 'retry')),
              ),
            ),
          ),
    );
  }
}
