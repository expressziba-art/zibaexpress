import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/features/product_gallery.dart';
import 'package:zibaexpress/features/product_details.dart';

void main() {
  test('Labels identify colour and size', () {
    for (final l in ['en', 'ar', 'ckb']) {
      expect(
        productOptionLabel({
          'color': 'Blue',
          'size': 'XL',
        }, l).split(':').length,
        3,
      );
    }
  });
  testWidgets('Swipe photos and open zoom viewer', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 360,
            child: ProductGallery(
              images: [
                'https://example.com/1.jpg',
                'https://example.com/2.jpg',
              ],
              language: 'en',
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.drag(find.byType(PageView), const Offset(-700, 0));
    await t.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    await t.tapAt(t.getCenter(find.byType(PageView)));
    await t.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsNothing);
    await t.tapAt(t.getCenter(find.byType(PageView)) + const Offset(60, 0));
    await t.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsWidgets);
    expect(
      t
          .widget<InteractiveViewer>(find.byType(InteractiveViewer).first)
          .maxScale,
      5,
    );
    await t.tap(find.byType(CloseButton));
    await t.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(t.takeException(), isNull);
  });
}
