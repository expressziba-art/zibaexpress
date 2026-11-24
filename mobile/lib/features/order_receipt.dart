import '../core/currency_text.dart';
import 'shipment_details.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/brand.dart';
import '../core/store.dart';
import '../core/strings.dart';
import '../main.dart' show money;
import 'return_request.dart';
import 'cancel_order.dart';
import 'verified_reviews.dart';
import 'buyer_questions.dart';

class OrderReceipt extends StatefulWidget {
  final Json order;
  final String language;
  final VoidCallback? onCancelled;
  const OrderReceipt({
    super.key,
    required this.order,
    required this.language,
    this.onCancelled,
  });
  @override
  State<OrderReceipt> createState() => _OrderReceiptState();
}

class _OrderReceiptState extends State<OrderReceipt> {
  bool cancelled = false;
  @override
  void didUpdateWidget(covariant OrderReceipt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.order['id'] != widget.order['id']) cancelled = false;
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.language;
    final order = widget.order;
    final packages = List<Json>.from(order['order_packages'] as List? ?? []);
    final address = order['address'] as Map? ?? {};
    final items =
        (order['order_items'] ?? order['items'] ?? <dynamic>[]) as List;
    final history =
        List<Json>.from(order['order_status_history'] as List? ?? [])..sort(
          (a, b) =>
              (a['created_at'] as String).compareTo(b['created_at'] as String),
        );
    final status = cancelled
        ? 'cancelled'
        : order['status'] as String? ?? 'placed';
    final terminal = ['cancelled', 'returned'].contains(status);
    Widget panel(String title, List<Widget> content) => Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Brand.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          ...content,
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Theme.of(context).colorScheme.primary,
                Color.lerp(
                  Theme.of(context).colorScheme.primary,
                  Colors.white,
                  .25,
                )!,
              ],
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '#ZE-${order['number']}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    terminal
                        ? Icons.info_outline
                        : Icons.local_shipping_outlined,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr(l, status),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              CurrencyText(
                money((order['total'] as num).toInt(), l),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        if (status == 'placed' && order['id'] != null)
          CancelOrderButton(
            orderId: order['id'] as String,
            language: l,
            onCancelled: () {
              setState(() => cancelled = true);
              widget.onCancelled?.call();
            },
          ),
        if (packages.length < 2)
          ShipmentDetails(order: order, language: l)
        else
          for (final package in packages)
            panel('${tr(l, "package")} · ${package["store_name"]}', [
              Text(
                tr(
                  l,
                  cancelled || status == 'cancelled'
                      ? 'cancelled'
                      : package['stage'] as String,
                ),
              ),
              for (final item in items.whereType<Map>().where(
                (i) => i['package_id'] == package['id'],
              ))
                Text('${localized(item["name"], l)} × ${item["quantity"]}'),
              if (package['received_at'] != null)
                Text(
                  '${tr(l, "returnUntil")} · ${DateFormat.yMd(l == "ckb" ? "ar" : l).add_jm().format(DateTime.parse(package["received_at"] as String).add(const Duration(hours: 24)).toLocal())}',
                ),
              ReturnRequestPanel(
                key: ValueKey(package['id']),
                language: l,
                order: {
                  'id': order['id'],
                  'package_id': package['id'],
                  'status':
                      package['received_at'] != null &&
                          DateTime.now()
                                  .toUtc()
                                  .difference(
                                    DateTime.parse(
                                      package['received_at'] as String,
                                    ),
                                  )
                                  .inHours <
                              24
                      ? 'delivered'
                      : 'closed',
                  'return_requests': (order['return_requests'] as List? ?? [])
                      .whereType<Map>()
                      .where((r) => r['package_id'] == package['id'])
                      .toList(),
                },
              ),
            ]),
        panel(tr(l, 'deliveryDetails'), [
          Text(
            '${address['full_name'] ?? ''}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Text('${address['phone'] ?? ''}'),
          Text(
            [
              address['governorate'],
              address['city'],
              address['neighborhood'],
              address['street'],
            ].where((v) => v != null && v.toString().isNotEmpty).join(' - '),
          ),
          if ((address['instructions'] ?? '').toString().isNotEmpty)
            Text(address['instructions'].toString()),
        ]),
        if (order['id'] is String)
          BuyerQuestionLink(
            target: order['id'] as String,
            order: true,
            language: l,
          ),
        panel(tr(l, 'orderSummary'), [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(localized(item['name'], l)),
                        CurrencyText(
                          '${item['quantity']} x ${money((item['unit_price'] as num).toInt(), l)}',
                          style: const TextStyle(color: Brand.muted),
                        ),
                        if (item['id'] is String &&
                            status != 'cancelled' &&
                            (packages.length > 1
                                ? packages.any(
                                    (k) =>
                                        k['id'] == item['package_id'] &&
                                        k['received_at'] != null,
                                  )
                                : status == 'delivered' ||
                                      history.any(
                                        (h) => h['status'] == 'delivered',
                                      )))
                          ReviewItemButton(
                            key: ValueKey(item['id']),
                            item: item['id'] as String,
                            language: l,
                          ),
                        if (item['attributes'] is Map &&
                            (item['attributes'] as Map).isNotEmpty)
                          Text(
                            variantLabel(
                              Map<String, dynamic>.from(
                                item['attributes'] as Map,
                              ),
                              l,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  CurrencyText(
                    money(
                      (item['unit_price'] as num).toInt() *
                          (item['quantity'] as num).toInt(),
                      l,
                    ),
                  ),
                ],
              ),
            ),
          const Divider(),
          for (final entry in [
            ('subtotal', 'subtotal'),
            ('discount', 'discount'),
            ('deliveryFee', 'delivery_fee'),
            ('total', 'total'),
          ])
            if (order[entry.$2] != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(child: Text(tr(l, entry.$1))),
                    CurrencyText(
                      money((order[entry.$2] as num).toInt(), l),
                      style: TextStyle(
                        fontWeight: entry.$2 == 'total'
                            ? FontWeight.w900
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 12),
          Text(tr(l, 'cod')),
          const SizedBox(height: 12),
          Text(tr(l, 'returnInfo')),
        ]),
        if (history.isNotEmpty)
          panel(tr(l, 'orderTracking'), [
            for (final event in history)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.check_circle,
                  color: terminal
                      ? Brand.muted
                      : Theme.of(context).colorScheme.primary,
                ),
                title: Text(tr(l, event['status'] as String)),
                subtitle: Text(
                  DateFormat.yMMMd(l == 'ckb' ? 'ar' : l).add_jm().format(
                    DateTime.parse(event['created_at'] as String).toLocal(),
                  ),
                ),
              ),
          ]),
        if (packages.length < 2 && order['id'] != null)
          ReturnRequestPanel(order: order, language: l),
      ],
    );
  }
}
