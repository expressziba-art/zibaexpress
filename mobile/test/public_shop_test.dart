import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zibaexpress/core/store.dart';
import 'package:zibaexpress/demo.dart' show samples;
import 'package:zibaexpress/features/public_shop.dart';
import 'package:zibaexpress/features/storefront.dart' show ProductCard;
import 'storefront_test.dart' show TestLocale, TestFavorites;

void main() {
  testWidgets('Seller attribution opens the matching shop and its catalog', (
    tester,
  ) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              const Scaffold(body: SellerAttribution(id: 'store-a')),
        ),
        GoRoute(
          path: '/shop/:id',
          builder: (_, state) => PublicShop(id: state.pathParameters['id']!),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localeProvider.overrideWith(TestLocale.new),
          favoritesProvider.overrideWith(TestFavorites.new),
          publicShopProvider.overrideWith((ref, id) async {
            expect(id, 'store-a');
            return {
              'store_name': 'Duhok Electronics',
              'shop_description': 'Used computer parts',
              'shop_banner_url': '',
            };
          }),
          shopProductsProvider.overrideWith((ref, key) async {
            expect(key, ('store-a', 0));
            return [Product.fromJson(samples.first)];
          }),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sold by Duhok Electronics'));
    await tester.pumpAndSettle();
    expect(find.text('Used computer parts'), findsOneWidget);
    expect(find.byType(ProductCard), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Visit shop'), findsOneWidget);
  });
}
