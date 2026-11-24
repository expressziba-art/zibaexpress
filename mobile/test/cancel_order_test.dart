import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/strings.dart';
import 'package:zibaexpress/features/cancel_order.dart';
import 'package:zibaexpress/features/order_receipt.dart';

void main() {
  for (final l in ['en', 'ar', 'ckb']) {
    testWidgets('Cancellation confirms before submitting in $l', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var sent = 0, success = 0;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: CancelOrderButton(
                orderId: 'order',
                language: l,
                onCancelled: () => success++,
                submitCancellation: () async {
                  sent++;
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text(tr(l, 'cancelOrder')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr(l, 'keepOrder')));
      await tester.pumpAndSettle();
      expect(sent, 0);
      await tester.tap(find.text(tr(l, 'cancelOrder')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr(l, 'confirmCancelOrder')));
      await tester.pumpAndSettle();
      expect(sent, 1);
      expect(success, 1);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('Cancellation blocks repeat taps and shows retryable errors', (
    tester,
  ) async {
    final pending = Completer<void>();
    var success = false;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: CancelOrderButton(
              orderId: 'order',
              language: 'en',
              onCancelled: () => success = true,
              submitCancellation: () => pending.future,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Cancel order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes, cancel order'));
    await tester.pump();
    expect(
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNull,
    );
    pending.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(success, isFalse);
    expect(find.text(tr('en', 'cancelOrderFailed')), findsOneWidget);
    expect(
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNotNull,
    );
  });
  testWidgets('Only placed orders offer customer cancellation', (tester) async {
    for (final status in ['placed', 'confirmed', 'delivered', 'cancelled']) {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: OrderReceipt(
                  language: 'en',
                  order: {
                    'id': 'order',
                    'number': 1,
                    'total': 1000,
                    'status': status,
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(CancelOrderButton),
        status == 'placed' ? findsOneWidget : findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });
}
