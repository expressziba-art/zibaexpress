import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/store.dart';
import 'package:zibaexpress/features/favorite_button.dart';

import 'storefront_test.dart' show TestFavorites, TestLocale;

class DelayedFavorites extends TestFavorites {
  final result = Completer<bool?>();
  int calls = 0;

  @override
  Future<bool?> toggle(String id) {
    calls++;
    return result.future;
  }
}

void main() {
  testWidgets('Two rapid taps submit once and confirm after saving', (
    tester,
  ) async {
    final favorites = DelayedFavorites();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoritesProvider.overrideWith(() => favorites),
          localeProvider.overrideWith(TestLocale.new),
        ],
        child: const MaterialApp(
          home: Scaffold(body: FavoriteButton(productId: 'a')),
        ),
      ),
    );
    final button = find.byType(IconButton);
    await tester.tap(button);
    await tester.tap(button);
    await tester.pump();
    expect(favorites.calls, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    favorites.result.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('Added to favourites'), findsOneWidget);
    expect(tester.widget<IconButton>(button).onPressed, isNotNull);
  });
}
