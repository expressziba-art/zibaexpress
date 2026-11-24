import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/store.dart';
import 'package:zibaexpress/core/strings.dart';
import 'package:zibaexpress/demo.dart' show samples, sampleDetail;
import 'package:zibaexpress/main.dart' show detailProvider;
import 'package:zibaexpress/features/product_details.dart';
import 'package:zibaexpress/features/checkout_preview.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:zibaexpress/core/sorani_localizations.dart';

import 'storefront_test.dart' show TestLocale, TestCart, TestFavorites;

Widget harness(Widget child, String language, {bool withCart = false}) =>
    ProviderScope(
      overrides: [
        localeProvider.overrideWith(TestLocale.new),
        cartProvider.overrideWith(withCart ? SeedCart.new : TestCart.new),
        favoritesProvider.overrideWith(TestFavorites.new),
        detailProvider.overrideWith((ref, id) async => sampleDetail(id)),
      ],
      child: MaterialApp(
        locale: Locale(language),
        supportedLocales: const [Locale('en'), Locale('ar'), Locale('ckb')],
        localizationsDelegates: const [
          SoraniMaterialDelegate(),
          SoraniWidgetsDelegate(),
          SoraniCupertinoDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: child,
      ),
    );

class SeedCart extends TestCart {
  @override
  Map<String, (Product, int)> build() {
    final p = Product.fromJson(samples.first);
    return {p.variantId: (p, 2)};
  }
}

void main() {
  for (final language in ['en', 'ar', 'ckb']) {
    testWidgets('Product details fit phone layout in $language', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      TestLocale.language = language;
      await tester.pumpWidget(harness(const ProductScreen(id: '1'), language));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(tr(language, 'add')), findsOneWidget);
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -450),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
    testWidgets('Checkout preview fits phone layout in $language', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      TestLocale.language = language;
      await tester.pumpWidget(
        harness(const CheckoutPreview(), language, withCart: true),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'Sold-out variant cannot be purchased; available variant respects quantity limit',
    (tester) async {
      TestLocale.language = 'en';
      await tester.pumpWidget(harness(const ProductScreen(id: '1'), 'en'));
      await tester.pumpAndSettle();
      final limited = find.text('edition: Limited · Unavailable');
      await tester.ensureVisible(limited);
      expect(
        tester
            .widget<ChoiceChip>(
              find.ancestor(of: limited, matching: find.byType(ChoiceChip)),
            )
            .onSelected,
        isNull,
      );
      final plus = find.text('edition: Plus');
      await tester.ensureVisible(plus);
      await tester.tap(plus);
      await tester.pumpAndSettle();
      final increase = find.byWidgetPredicate(
        (widget) =>
            widget is IconButton && widget.tooltip == 'Increase quantity',
      );
      await tester.ensureVisible(increase);
      await tester.tap(increase);
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(increase).onPressed, isNull);
      await tester.tap(find.text('Add to cart'));
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ProductScreen)),
      );
      expect(container.read(cartProvider)['variant-1-plus']?.$2, 2);
    },
  );
  testWidgets(
    'Preview validates delivery details, shows totals and never clears the cart',
    (tester) async {
      TestLocale.language = 'en';
      await tester.pumpWidget(
        harness(const CheckoutPreview(), 'en', withCart: true),
      );
      await tester.pumpAndSettle();
      final review = find.widgetWithText(FilledButton, 'Review order');
      await tester.drag(find.byType(ListView), const Offset(0, -1000));
      await tester.pumpAndSettle();
      await tester.ensureVisible(review);
      await tester.tap(review);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, 1200));
      await tester.pumpAndSettle();
      expect(find.text('Please complete this field'), findsWidgets);
      await tester.drag(find.byType(ListView), const Offset(0, 1200));
      await tester.pumpAndSettle();
      final sample = find.text('Use sample details');
      await tester.ensureVisible(sample);
      await tester.tap(sample);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -1300));
      await tester.pumpAndSettle();
      await tester.ensureVisible(review);
      await tester.tap(review);
      await tester.pumpAndSettle();
      final confirm = find.widgetWithText(
        FilledButton,
        'Preview confirmation · no real order',
      );
      await tester.scrollUntilVisible(
        confirm,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, 1200));
      await tester.pumpAndSettle();
      expect(find.text('Your preview is complete'), findsOneWidget);
      expect(find.text('ZE-DEMO'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CheckoutPreview)),
      );
      expect(container.read(cartProvider).values.first.$2, 2);
      expect(tester.takeException(), isNull);
    },
  );
}
