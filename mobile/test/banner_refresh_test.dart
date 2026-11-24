import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/store.dart';
import 'package:zibaexpress/demo.dart' show browse, sampleCategories;
import 'package:zibaexpress/features/storefront.dart';
import 'storefront_test.dart' show TestLocale, TestCart, TestFavorites;

void main() {
  testWidgets('Saved banners refresh while preserving the chosen appearance', (
    tester,
  ) async {
    var calls = 0;
    final changed = Completer<List<Json>>();
    TestLocale.language = 'en';
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          demoModeProvider.overrideWithValue(true),
          localeProvider.overrideWith(TestLocale.new),
          cartProvider.overrideWith(TestCart.new),
          favoritesProvider.overrideWith(TestFavorites.new),
          catalogProvider.overrideWith((ref, q) async => browse(q)),
          categoriesProvider.overrideWith((ref) async => sampleCategories),
          bannersProvider.overrideWith((ref) async {
            calls++;
            if (calls == 2) return changed.future;
            return <Json>[
              {
                'id': 'campaign',
                'title': {'en': 'Campaign'},
                'gradient': calls == 1 ? 'ocean' : 'sunset',
              },
            ];
          }),
        ],
        child: const MaterialApp(home: Shop()),
      ),
    );
    await tester.pumpAndSettle();
    List<Color> colors() =>
        ((tester
                            .widget<DecoratedBox>(
                              find.byKey(const ValueKey('banner-gradient')),
                            )
                            .decoration
                        as BoxDecoration)
                    .gradient
                as LinearGradient)
            .colors;
    final initialColors = colors();
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(calls, 2);
    expect(colors(), initialColors);
    changed.complete([
      {
        'id': 'campaign',
        'title': {'en': 'Campaign'},
        'gradient': 'sunset',
      },
    ]);
    await tester.pumpAndSettle();
    expect(colors(), initialColors);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 15));
    expect(calls, 2);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(calls, 3);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
