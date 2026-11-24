import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/features/checkout_review_list.dart';
void main() {
  testWidgets('Review action floats then returns inline at the end', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CheckoutReviewList(
      action: FilledButton(onPressed: () => taps++, child: const Text('Review')),
      children: const [SizedBox(height: 1500)],
    ))));
    await tester.pumpAndSettle();
    expect(find.byType(Positioned), findsOneWidget);
    await tester.tap(find.text('Review').hitTestable());
    expect(taps, 1);
    final list = tester.widget<ListView>(find.byType(ListView));
    list.controller!.jumpTo(list.controller!.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.byType(Positioned), findsNothing);
    await tester.tap(find.text('Review').hitTestable());
    expect(taps, 2);
  });
}
