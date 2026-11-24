import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/features/notifications.dart';
import 'package:zibaexpress/core/strings.dart';
import 'customer_flow_test.dart' show harness;
import 'storefront_test.dart' show TestLocale;

void main() {
  for (final l in ['en', 'ar', 'ckb']) {
    testWidgets('Inbox fits 320px with larger text in $l', (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      TestLocale.language = l;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            customerNotificationsProvider.overrideWith(
              (ref) async => [
                {
                  'id': 'notice',
                  'order_status': 'out_for_delivery',
                  'read_at': null,
                },
              ],
            ),
          ],
          child: harness(
            const MediaQuery(
              data: MediaQueryData(
                size: Size(320, 700),
                textScaler: TextScaler.linear(1.3),
              ),
              child: NotificationsScreen(),
            ),
            l,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.text(notificationText({'order_status': 'out_for_delivery'}, l)),
        findsOneWidget,
      );
    });
  }
  testWidgets('Inbox has useful empty and network failure states', (
    tester,
  ) async {
    TestLocale.language = 'en';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerNotificationsProvider.overrideWith((ref) async => []),
        ],
        child: harness(const NotificationsScreen(), 'en'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(tr('en', 'noOrderUpdates')), findsOneWidget);
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('failed'),
        overrides: [
          customerNotificationsProvider.overrideWith(
            (ref) async => throw Exception('offline'),
          ),
        ],
        child: harness(const NotificationsScreen(), 'en'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(tr('en', 'networkHelp')), findsOneWidget);
    expect(find.text(tr('en', 'retry')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
