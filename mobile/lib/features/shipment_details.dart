import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/store.dart';
import '../core/strings.dart';

class ShipmentDetails extends StatelessWidget {
  final Json order;
  final String language;
  const ShipmentDetails({
    super.key,
    required this.order,
    required this.language,
  });
  @override
  Widget build(BuildContext context) {
    final details = order['delivery_details'];
    if (details is! Map ||
        !details.values.any(
          (v) => v != null && v.toString().trim().isNotEmpty,
        )) {
      return const SizedBox.shrink();
    }
    final l = language;
    final eta = DateTime.tryParse(details['estimated_date']?.toString() ?? '');
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(l, label),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
          SelectableText(value, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(l, 'shipmentDetails'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (eta != null &&
                ![
                  'delivered',
                  'returned',
                  'refunded',
                  'cancelled',
                ].contains(order['status']))
              line(
                'estimatedDelivery',
                [
                  DateFormat.yMMMd(l == 'ckb' ? 'ar' : l).format(eta),
                  if ((details['estimated_window']?.toString() ?? '')
                      .isNotEmpty)
                    details['estimated_window'].toString(),
                ].join(' · '),
              ),
            for (final entry in [
              ('assignedDriver', 'driver_name'),
              ('driverPhone', 'driver_phone'),
              ('courierName', 'courier'),
              ('trackingNumber', 'tracking_number'),
            ])
              if ((details[entry.$2]?.toString() ?? '').trim().isNotEmpty)
                line(entry.$1, details[entry.$2].toString()),
            if ((details['customer_note']?.toString() ?? '')
                .trim()
                .isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                tr(l, 'returnCustomerNote'),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
              Text(
                details['customer_note'].toString(),
                style: const TextStyle(color: Color(0xffb42318)),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              tr(l, 'estimatedDeliveryHint'),
              style: const TextStyle(fontSize: 11, color: Color(0xff667085)),
            ),
          ],
        ),
      ),
    );
  }
}
