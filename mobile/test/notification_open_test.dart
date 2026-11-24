import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/features/notifications.dart';

void main() {
 test('Chat notification opens exact conversation', () { expect(buyerNotificationRoute({'conversation_id':'thread-7'}), '/chat/thread-7'); });
  for (final idKey in ['id', 'notification_id']) {
    test(
      'Inbox/push opens its order and acknowledges only that message: $idKey',
      () async {
        final events = <String>[];
        await openBuyerNotification(
          {'order_id': 'order-42', idKey: 'notice-9'},
          navigate: (route) => events.add(route),
          markRead: (id) async => events.add(id),
          refresh: () => events.add('refresh'),
          onError: () => fail('Unexpected error'),
        );
        expect(events, ['/order/order-42', 'notice-9', 'refresh']);
      },
    );
  }
  test(
    'Failed acknowledgement still opens order and reports retryable failure',
    () async {
      final events = <String>[];
      await openBuyerNotification(
        {'order_id': 'order-42', 'id': 'notice-9'},
        navigate: (route) => events.add(route),
        markRead: (_) async => throw Exception('offline'),
        refresh: () => events.add('refresh'),
        onError: () => events.add('error'),
      );
      expect(events, ['/order/order-42', 'error']);
    },
  );
  test('Notification without an order returns to the inbox', () {
    expect(buyerNotificationRoute({}), '/notifications');
  });
}
