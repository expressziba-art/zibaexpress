import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/store.dart';
import 'package:zibaexpress/demo.dart' show browse, sampleCategories;
import 'package:zibaexpress/features/storefront.dart';
import 'storefront_test.dart' show TestLocale, TestCart, TestFavorites;

void main() {
  test('Price and stock filters compose with search and sorting', () {
    final items = browse(
      const Query(maxPrice: 50000, available: true, sort: 'price_asc'),
    );
    expect(items, isNotEmpty);
    expect(items.every((p) => p.price <= 50000 && p.stock > 0), isTrue);
    for (var i = 1; i < items.length; i++) {
      expect(items[i].price >= items[i - 1].price, isTrue);
    }
    expect(
      browse(const Query(search: 'no-such-product-123', maxPrice: 50000)),
      isEmpty,
    );
    expect(const Query(maxPrice: 25000), isNot(const Query(maxPrice: 50000)));
  });
  testWidgets('Search empty state resets to products', (tester) async {
    TestLocale.language = 'en';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localeProvider.overrideWith(TestLocale.new),
          cartProvider.overrideWith(TestCart.new),
          favoritesProvider.overrideWith(TestFavorites.new),
          catalogProvider.overrideWith((ref, q) async => browse(q)),
          categoriesProvider.overrideWith((ref) async => sampleCategories),
          bannersProvider.overrideWith((ref) async => <Json>[]),
        ],
        child: const MaterialApp(home: Shop()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'no-such-product-123');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -650),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('No products match.'), findsOneWidget);
    final reset = find.widgetWithText(TextButton, 'Clear search').last;
    await tester.ensureVisible(reset);
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(find.byType(ProductCard), findsWidgets);
    await tester.enterText(find.byType(TextField).first, 'Headphones');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Headphones'), findsOneWidget);
    await tester.tap(find.text('Clear history'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ActionChip, 'Headphones'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
