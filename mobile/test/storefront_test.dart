import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/store.dart';
import 'package:zibaexpress/demo.dart' show browse, sampleCategories;
import 'package:zibaexpress/main.dart' show ZibaApp;
import 'package:zibaexpress/features/storefront.dart' show ProductCard;
import 'package:zibaexpress/core/strings.dart';
import 'package:zibaexpress/core/catalog_layout.dart';

class TestLocale extends LocaleState {
  static String language = 'en';
  @override
  String build() => language;
  @override
  Future<void> set(String value) async {
    state = value;
  }
}

class TestCart extends CartState {
  @override
  Map<String, (Product, int)> build() => {};
  @override
  Future<void> change(Product p, int quantity) async {
    state = {...state, p.variantId: (p, quantity)};
  }
}

class TestFavorites extends FavoriteState {
  @override
  Set<String> build() => {};
}

void main() {
  test('Narrow catalog gives enlarged text a full-width card', () {
    expect(CatalogLayout(320, const TextScaler.linear(2)).columns, 1);
    expect(CatalogLayout(320, TextScaler.noScaling).columns, 2);
  });
  test('Category sidebar keeps two product columns on narrow phones', () {
    for (final width in [190.0, 220.0, 270.0, 320.0, 390.0]) {
      expect(CatalogLayout(width, TextScaler.noScaling).columns, 2);
    }
  });
  for (final width in [320.0, 390.0, 768.0, 1024.0, 1200.0]) {
    for (final language in ['en', 'ar', 'ckb']) {
      testWidgets('Storefront fits $width px in $language', (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        TestLocale.language = language;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localeProvider.overrideWith(TestLocale.new),
              cartProvider.overrideWith(TestCart.new),
              favoritesProvider.overrideWith(TestFavorites.new),
              catalogProvider.overrideWith((ref, q) async => browse(q)),
              categoriesProvider.overrideWith(
                (ref) async => [
                  {
                    'id': 'pets',
                    'slug': 'pets',
                    'name': {
                      'en': 'Pet Supplies',
                      'ar': 'مستلزمات حيوانات أليفة',
                      'ckb': 'پێداویستیی ئاژەڵی ماڵی',
                    },
                  },
                  ...sampleCategories,
                ],
              ),
              bannersProvider.overrideWith((ref) async => <Json>[]),
            ],
            child: const ZibaApp(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        expect(find.text('zibaExpress', findRichText: true), findsOneWidget);
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -950),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        expect(find.byType(ProductCard), findsWidgets);
        final cards = find.byType(ProductCard);
        expect(tester.getSize(cards.at(0)), tester.getSize(cards.at(1)));
        final photo = find
            .descendant(of: cards.first, matching: find.byType(AspectRatio))
            .first;
        final photoSize = tester.getSize(photo);
        expect(photoSize.height, lessThan(photoSize.width));
        expect(find.text('+ Add to cart'), findsNothing);
        expect(
          find.descendant(of: cards.first, matching: find.byType(FilledButton)),
          findsNothing,
        );
        expect(find.text(tr(language, 'shopByCategory')), findsNothing);
        expect(find.text(tr(language, 'freshFinds')), findsNothing);
        await tester.tap(find.byIcon(Icons.grid_view_rounded));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        final sidebar = find.byKey(const ValueKey('category-rail-all'));
        expect(sidebar, findsOneWidget);
        expect(
          tester.getTopLeft(sidebar).dx,
          lessThan(tester.getTopLeft(find.byType(ProductCard).first).dx),
        );
        await tester.tap(find.byKey(const ValueKey('category-rail-pets')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        expect(find.text(tr(language, 'noMatchingProducts')), findsOneWidget);
        await tester.tap(sidebar);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(ProductCard), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
