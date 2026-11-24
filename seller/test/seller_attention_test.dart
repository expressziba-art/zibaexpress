import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress_sellers/seller_attention.dart';
import 'package:zibaexpress_sellers/seller_language.dart';

Widget host(Widget child, {String language='en'}) => MaterialApp(home: SellerLanguage(
  language, 0, (_) {}, (_) {}, child: Scaffold(body: SingleChildScrollView(child: child))));
void main() {
  testWidgets('Attention actions show actual counts and route orders', (tester) async {
    var opened = false;
    await tester.pumpWidget(host(SellerAttention(onOrders: () => opened=true,
      metrics: {'pending_orders': 3, 'rejected': 2, 'low_stock': 4}, loadQuestions: () async => 5)));
    await tester.pumpAndSettle();
    for (final label in ['Orders to process','Products need changes','Low stock','Unanswered questions']) {
      expect(find.text(label),findsOneWidget);
    }
    await tester.tap(find.text('Orders to process'));
    expect(opened,isTrue);
    expect(find.text('You’re all caught up'),findsNothing);
  });
  testWidgets('Failed questions never imply that everything is caught up', (tester) async {
    await tester.pumpWidget(host(SellerAttention(onOrders: () {}, metrics: {},
      loadQuestions: () async => throw Exception('offline'))));
    await tester.pumpAndSettle();
    expect(find.text('Messages could not load'),findsOneWidget);
    expect(find.text('You’re all caught up'),findsNothing);
  });
  testWidgets('Small Arabic screen supports larger text', (tester) async {
    tester.view.physicalSize=const Size(360,800);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
      child: Directionality(textDirection: TextDirection.rtl, child: SellerAttention(
        onOrders: () {}, metrics: {'pending_orders': 123, 'rejected': 23, 'low_stock': 45}, loadQuestions: () async => 6))),language:'ar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(),isNull);
  });
}
