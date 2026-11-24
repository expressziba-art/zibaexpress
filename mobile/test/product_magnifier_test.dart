import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/features/product_magnifier.dart';

void main() {
  testWidgets('Hold shows square lens above finger, moves and releases', (
    t,
  ) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              height: 300,
              child: ProductMagnifier(url: 'https://example.com/product.jpg'),
            ),
          ),
        ),
      ),
    );
    final point = t.getCenter(find.byType(ProductMagnifier));
    final gesture = await t.startGesture(point);
    await t.pump(const Duration(milliseconds: 600));
    final lens = find.byKey(const ValueKey('product-magnifier-lens'));
    expect(lens, findsOneWidget);
    expect(t.getSize(lens), const Size(160, 160));
    expect(t.getBottomLeft(lens).dy, lessThan(point.dy));
    final before = t.getTopLeft(lens);
    await gesture.moveBy(const Offset(30, 20));
    await t.pump();
    expect(t.getTopLeft(lens), before + const Offset(30, 20));
    await gesture.up();
    await t.pump();
    expect(lens, findsNothing);
    expect(t.takeException(), isNull);
  });
}
