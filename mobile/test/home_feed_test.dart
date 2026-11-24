import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/store.dart';
import 'package:zibaexpress/features/home_feed.dart';
import 'package:zibaexpress/features/ad_carousel.dart';
import 'package:zibaexpress/features/storefront.dart';
import 'storefront_test.dart' show TestFavorites, TestLocale;

void main() {
  testWidgets(
    'Home collapses header, keeps search, appends/retries pages lazily',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var fail = true;
      final requested = <int>[];
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            localeProvider.overrideWith(TestLocale.new),
            favoritesProvider.overrideWith(TestFavorites.new),
            bannersProvider.overrideWith((ref) async => <Json>[]),
            catalogProvider.overrideWith((ref, q) async {
              requested.add(q.page);
              if (q.page == 1 && fail) throw Exception('offline');
              return List.generate(
                q.page < 2 ? 20 : 0,
                (i) => Product.fromJson({
                  'id': 'p${q.page * 20 + i}',
                  'variant_id': 'v${q.page * 20 + i}',
                  'name': {'en': 'Product ${q.page * 20 + i}'},
                  'price': 1000,
                  'stock': 5,
                }),
              );
            }),
          ],
          child: MaterialApp(
            home: Scaffold(
              bottomNavigationBar: const SizedBox(
                key: ValueKey('nav'),
                height: 54,
              ),
              body: HomeFeed(
                query: const Query(),
                language: 'en',
                showBanner: true,
                header: const SizedBox(height: 48, child: Text('Brand')),
                search: const TextField(key: ValueKey('sticky-search')),
                heading: const Text('Latest products'),
                empty: () => const Text('Empty'),
                onOpenBanner: (_) {},
                onOffers: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getSize(find.byType(AdCarousel)).width, 390);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('sticky-search'))).dy,
        52,
      );
      final navY = tester.getTopLeft(find.byKey(const ValueKey('nav'))).dy;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('sticky-search'))).dy,
        4,
      );
      expect(tester.getTopLeft(find.byKey(const ValueKey('nav'))).dy, navY);
      final gesture = await tester.startGesture(const Offset(195, 400));
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 150));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('sticky-search'))).dy,
        52,
      );
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      expect(requested.where((p) => p == 1).length, 1);
      expect(find.byType(ProductCard), findsWidgets);
      fail = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(requested.where((p) => p == 1).length, 2);
      expect(find.byType(ProductCard).evaluate().length, lessThan(40));
      final controller = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!;
      final position = controller.offset;
      final nav = Navigator.of(tester.element(find.byType(HomeFeed)));
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Details')),
        ),
      );
      await tester.pumpAndSettle();
      nav.pop();
      await tester.pumpAndSettle();
      expect(controller.offset, position);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
