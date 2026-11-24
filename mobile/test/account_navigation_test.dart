import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zibaexpress/main.dart' show router, detailProvider;
import 'package:zibaexpress/features/notifications.dart';
import 'package:zibaexpress/core/store.dart';
import 'package:zibaexpress/demo.dart'
    show browse, sampleCategories, sampleDetail;
import 'storefront_test.dart' show TestLocale, TestCart, TestFavorites;

void main() {
  for (final path in [
    '/account',
    '/notifications',
    '/product/1',
    '/checkout',
  ]) {
    testWidgets('$path keeps a home page for system Back', (tester) async {
      final testRouter = GoRouter(
        routes: router.configuration.routes,
        initialLocation: path,
      );
      addTearDown(testRouter.dispose);
      TestLocale.language = 'en';
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            demoModeProvider.overrideWithValue(true),
            detailProvider.overrideWith((ref, id) async => sampleDetail(id)),
            customerNotificationsProvider.overrideWith((ref) async => <Json>[]),
            localeProvider.overrideWith(TestLocale.new),
            cartProvider.overrideWith(TestCart.new),
            favoritesProvider.overrideWith(TestFavorites.new),
            catalogProvider.overrideWith((ref, q) async => browse(q)),
            categoriesProvider.overrideWith((ref) async => sampleCategories),
            bannersProvider.overrideWith((ref) async => <Json>[]),
          ],
          child: MaterialApp.router(routerConfig: testRouter),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(testRouter.canPop(), isTrue);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(testRouter.routeInformationProvider.value.uri.path, '/');
      expect(testRouter.canPop(), isFalse);
      if (path == '/product/1') {
        var exits = 0;
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'SystemNavigator.pop') exits++;
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(find.text('Press Back again to exit'), findsOneWidget);
        expect(exits, 0);
        await tester.pump(const Duration(seconds: 3));
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(exits, 0);
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(exits, 1);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
