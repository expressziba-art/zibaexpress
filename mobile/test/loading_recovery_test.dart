import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/store.dart';
import 'package:zibaexpress/core/feedback_widgets.dart';
import 'package:zibaexpress/core/strings.dart';
import 'package:zibaexpress/demo.dart' show browse, sampleCategories;
import 'package:zibaexpress/features/storefront.dart';
import 'storefront_test.dart' show TestLocale, TestCart, TestFavorites;

void main() {
  testWidgets(
    'Slow catalog shows placeholders then allows retry after offline failure',
    (tester) async {
      final delayed = Completer<List<Product>>();
      var attempts = 0;
      TestLocale.language = 'en';
      await tester.pumpWidget(
        ProviderScope(
          retry: (count, error) => null,
          overrides: [
            demoModeProvider.overrideWithValue(true),
            localeProvider.overrideWith(TestLocale.new),
            cartProvider.overrideWith(TestCart.new),
            favoritesProvider.overrideWith(TestFavorites.new),
            catalogProvider.overrideWith((ref, q) {
              attempts++;
              return attempts == 1 ? delayed.future : Future.value(browse(q));
            }),
            categoriesProvider.overrideWith((ref) async => sampleCategories),
            bannersProvider.overrideWith((ref) async => <Json>[]),
          ],
          child: const MaterialApp(home: Shop()),
        ),
      );
      await tester.pump();
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pump();
      expect(find.byType(CatalogPlaceholder), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(find.byType(CatalogPlaceholder), findsOneWidget);
      delayed.completeError(Exception('offline'));
      await tester.pumpAndSettle();
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.text(tr('en', 'networkHelp')), findsOneWidget);
      await tester.ensureVisible(find.text(tr('en', 'retry')));
      await tester.drag(find.byType(ListView).first, const Offset(0, -180));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('en', 'retry')));
      await tester.pumpAndSettle();
      expect(find.byType(ProductCard), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
