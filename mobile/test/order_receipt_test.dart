import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/features/order_receipt.dart';
import 'package:zibaexpress/core/strings.dart';
import 'customer_flow_test.dart' show harness;

void main() {
  for (final l in ['en', 'ar', 'ckb']) {
    testWidgets('Order receipt fits phone and shows only actual history in $l', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        harness(
          Scaffold(
            body: SingleChildScrollView(
              child: OrderReceipt(
                language: l,
                order: {
                  'number': 123,
                  'status': 'cancelled',
                  'total': 6000,
                  'subtotal': 1000,
                  'discount': 0,
                  'delivery_fee': 5000,
                  'address': {
                    'full_name': 'Sample Customer',
                    'phone': '07500000000',
                    'city': 'Erbil',
                    'street':
                        'A long sample street and building description for wrapping',
                  },
                  'order_items': [
                    {
                      'name': {
                        'en': 'Sample product',
                        'ar': 'منتج تجريبي',
                        'ckb': 'کاڵای نموونە',
                      },
                      'quantity': 1,
                      'unit_price': 1000,
                      'attributes': <String, dynamic>{},
                    },
                  ],
                  'order_status_history': [
                    {'status': 'placed', 'created_at': '2026-10-31T09:00:00Z'},
                    {
                      'status': 'cancelled',
                      'created_at': '2026-10-31T10:00:00Z',
                    },
                  ],
                },
              ),
            ),
          ),
          l,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('#ZE-123'), findsOneWidget);
      expect(find.text(tr(l, 'cancelled')), findsWidgets);
      expect(find.text(tr(l, 'delivered')), findsNothing);
    });
  }
}
