import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/features/verified_reviews.dart';

void main() {
  testWidgets('Card shows approved rating and count in narrow space', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productReviewsProvider(('product', 0)).overrideWith(
            (ref) async => {'count': 12, 'average': 4.5, 'items': <Map<String, dynamic>>[]},
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SizedBox(width: 75, child: ProductRating(product: 'product')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('4.5 (12)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('No approved reviews shows no invented stars', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productReviewsProvider(('product', 0)).overrideWith(
            (ref) async => {'count': 0, 'average': null, 'items': <Map<String, dynamic>>[]},
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: ProductRating(product: 'product')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star_rounded), findsNothing);
  });
}

