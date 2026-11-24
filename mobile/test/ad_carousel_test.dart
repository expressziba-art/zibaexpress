import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/features/ad_carousel.dart';
import 'package:zibaexpress/core/strings.dart';
import 'package:zibaexpress/core/appearance.dart';
import 'customer_flow_test.dart' show harness;

void main() {
  testWidgets('Reduced motion pauses rotation and allows manual paging', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: AdCarousel(
              language: 'en',
              onOpen: ignoreCategory,
              banners: [
                {
                  'title': {'en': 'First'},
                },
                {
                  'title': {'en': 'Second'},
                },
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 7));
    expect(find.text('First').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip(tr('en', 'nextAd')));
    await tester.pump();
    expect(find.text('Second').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  for (final language in ['en', 'ar', 'ckb']) {
    testWidgets('Theme gradient and right-half image fit 320px in $language', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        harness(
          Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 700),
                textScaler: TextScaler.linear(1.3),
              ),
              child: AdCarousel(
                language: language,
                onOpen: (_) {},
                banners: const [
                  {
                    'title': {
                      'en': 'Special offers for everyone',
                      'ar': 'عروض مميزة لجميع المنتجات',
                      'ckb': 'داشکاندنی تایبەت بۆ هەمووان',
                    },
                    'subtitle': {
                      'en': 'Explore the collection',
                      'ar': 'اكتشف المجموعة',
                      'ckb': 'کۆمەڵەکە ببینە',
                    },
                    'image_url': 'https://example.com/banner.png',
                    'gradient': 'ocean',
                  },
                ],
              ),
            ),
          ),
          language,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final image = find.byKey(const ValueKey('banner-right-image'));
      expect(image, findsOneWidget);
      expect(tester.getTopLeft(image).dx, 160);
      expect(tester.getSize(image).width, 160);
      expect(tester.getSize(image).height, 164);
      final box = tester.widget<DecoratedBox>(
        find.byKey(const ValueKey('banner-gradient')),
      );
      expect(
        ((box.decoration as BoxDecoration).gradient as LinearGradient).colors,
        [
          AppColorTheme.defaultTheme.palette.bar,
          AppColorTheme.defaultTheme.palette.primary,
        ],
      );
      await tester.pumpWidget(const SizedBox());
    });
  }
  test('Banner presets have safe backward-compatible purple default', () {
    expect(bannerGradients.length, 6);
    expect(bannerGradients['purple'], isNotNull);
  });
  for (final l in ['en', 'ar', 'ckb']) {
    testWidgets('Compact advertisement fits phone in $l', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        harness(
          Scaffold(
            body: AdCarousel(banners: const [], language: l, onOpen: (_) {}),
          ),
          l,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(AdCarousel)).height,
        lessThanOrEqualTo(200),
      );
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets('Advertisements rotate, pause and open category', (tester) async {
    String? opened;
    await tester.pumpWidget(
      harness(
        Scaffold(
          body: AdCarousel(
            language: 'en',
            onOpen: (id) => opened = id,
            banners: const [
              {
                'id': '1',
                'title': {'en': 'First campaign'},
                'category_id': 'electronics',
              },
              {
                'id': '2',
                'title': {'en': 'Second campaign'},
                'category_id': 'fashion',
              },
            ],
          ),
        ),
        'en',
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Second campaign').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip(tr('en', 'pauseAds')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.text('Second campaign').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Second campaign'));
    expect(opened, 'fashion');
    await tester.tap(find.byTooltip(tr('en', 'previousAd')));
    await tester.pumpAndSettle();
    expect(find.text('First campaign').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

void ignoreCategory(String? _) {}
