import '../core/currency_text.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../core/store.dart';
import '../core/strings.dart';
import '../core/feedback_widgets.dart';
import '../main.dart' show money;
import 'return_request.dart';
import 'ad_carousel.dart';

class OrderHistoryList extends ConsumerStatefulWidget {
  const OrderHistoryList({super.key, this.historyOnly = false});
  final bool historyOnly;
  @override
  ConsumerState<OrderHistoryList> createState() => _OrderHistoryListState();
}

class _OrderHistoryListState extends ConsumerState<OrderHistoryList> {
  String get bucket => widget.historyOnly ? 'archived' : 'active';
  String search = '';
  int page = 0;
  final controller = TextEditingController();
  Timer? debounce;

  @override
  void dispose() {
    debounce?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = ref.watch(localeProvider);
    final data = ref.watch(
      orderHistoryProvider((bucket: bucket, search: search, page: page)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tr(l, 'orders'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: tr(l, 'refreshOrders'),
              onPressed: () => ref.invalidate(orderHistoryProvider),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          tr(l, bucket == 'active' ? 'activeOrdersHint' : 'orderArchiveHint'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: tr(l, 'searchOrderHistory'),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: controller.text.isEmpty
                ? null
                : IconButton(
                    tooltip: tr(l, 'clearSearch'),
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      debounce?.cancel();
                      controller.clear();
                      setState(() {
                        search = '';
                        page = 0;
                      });
                    },
                  ),
          ),
          onChanged: (value) {
            setState(() {});
            debounce?.cancel();
            debounce = Timer(const Duration(milliseconds: 300), () {
              if (mounted) {
                setState(() {
                  search = value.trim();
                  page = 0;
                });
              }
            });
          },
          textInputAction: TextInputAction.search,
          onSubmitted: (value) {
            debounce?.cancel();
            setState(() {
              search = value.trim();
              page = 0;
            });
          },
        ),
        const SizedBox(height: 12),
        data.when(
          skipLoadingOnRefresh: true,
          data: (result) {
            final orders = (result['orders'] as List).cast<Json>();
            return Column(
              children: [
                if (orders.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      children: [
                        Icon(
                          bucket == 'active'
                              ? Icons.inventory_2_outlined
                              : Icons.history,
                          size: 40,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          tr(
                            l,
                            search.isNotEmpty
                                ? 'noOrderMatches'
                                : 'emptyOrderView_$bucket',
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        if (search.isNotEmpty)
                          TextButton.icon(
                            icon: const Icon(Icons.clear),
                            label: Text(tr(l, 'clearSearch')),
                            onPressed: () {
                              debounce?.cancel();
                              controller.clear();
                              setState(() {
                                search = '';
                                page = 0;
                              });
                            },
                          )
                        else
                          FilledButton.icon(
                            icon: const Icon(Icons.storefront_outlined),
                            label: Text(tr(l, 'browseProducts')),
                            onPressed: () => context.go('/?tab=1'),
                          ),
                        if (!widget.historyOnly && search.isEmpty && page == 0)
                          EmptyScreenBanner(
                            placement: 'empty_orders',
                            language: l,
                            onOffers: () => context.push('/offers'),
                            onOpen: (id) => context.go(
                              Uri(
                                path: '/',
                                queryParameters: {'tab': '1', 'category': ?id},
                              ).toString(),
                            ),
                          ),
                      ],
                    ),
                  ),
                for (final order in orders)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      onTap: () => context.push('/order/${order['id']}'),
                      title: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '#ZE-${order['number']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          if ((order['order_items'] as List).isNotEmpty)
                            Text(
                              localized(
                                (order['order_items'] as List).first['name'],
                                l,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ReturnUpdateSummary(order: order, language: l),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 3,
                          children: [
                            Text(
                              tr(l, order['status'] as String),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            CurrencyText(
                              money((order['total'] as num).toInt(), l),
                              style: const TextStyle(fontSize: 12),
                            ),
                            Text(
                              DateFormat.yMMMd(l == 'ckb' ? 'ar' : l).format(
                                DateTime.parse(
                                  order['created_at'] as String,
                                ).toLocal(),
                              ),
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                    ),
                  ),
                if (page > 0 || result['has_more'] == true)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: tr(l, 'previousOrders'),
                        onPressed: page > 0
                            ? () => setState(() => page--)
                            : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text('${page + 1}'),
                      IconButton(
                        tooltip: tr(l, 'nextOrders'),
                        onPressed: result['has_more'] == true
                            ? () => setState(() => page++)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
              ],
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, s) => LoadFailure(
            language: l,
            retry: () => ref.invalidate(orderHistoryProvider),
          ),
        ),
      ],
    );
  }
}
