import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress_sellers/product_photo_studio.dart';
import 'package:zibaexpress_sellers/photo_picker.dart';
import 'package:zibaexpress_sellers/seller_language.dart';

void main() {
  test('Layer draft restores original, cutout, transforms and opacity', () {
    final layer = PhotoLayer(Uint8List.fromList([1, 2, 3]))
      ..cutout = Uint8List.fromList([4, 5])
      ..rotation = 6.2
      ..x = -.3
      ..y = .2
      ..scale = 1.4
      ..opacity = .6;
    final restored = PhotoLayer.fromJson(jsonDecode(jsonEncode(layer.json())));
    expect(restored.id, layer.id);
    expect(restored.source, [1, 2, 3]);
    expect(restored.bytes, [4, 5]);
    expect(restored.rotation, 6.2);
    expect(restored.x, -.3);
    expect(restored.scale, 1.4);
    expect(restored.opacity, .6);
    restored.cleaned = false;
    expect(restored.bytes, [1, 2, 3]);
  });
  test('Duplicate has independent transforms and a distinct identity', () {
    final original = PhotoLayer(Uint8List.fromList([1]));
    final copy = original.copy(fresh: true)
      ..rotation = 2
      ..x = .3;
    expect(copy.id, isNot(original.id));
    expect(original.rotation, 0);
    expect(original.x, 0);
    expect(identical(original.source, copy.source), isTrue);
  });
  testWidgets('Three layers, independent rotation, deletion and history', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAEUlEQVR4nGP4z8DwH4QZYAwAR8oH+WdZbrcAAAAASUVORK5CYII=',
    );
    await tester.pumpWidget(
      SellerLanguage(
        'en',
        0,
        (_) {},
        (_) {},
        child: MaterialApp(
          home: ProductPhotoStudio(photo: ProductPhoto('test.png', bytes)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Duplicate'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Duplicate'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNWidgets(3));
    await tester.ensureVisible(find.byTooltip('Rotate right'));
    await tester.tap(find.byTooltip('Rotate right'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Redo'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Delete'));
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Gallery adds layers and background removal targets selected source',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAEUlEQVR4nGP4z8DwH4QZYAwAR8oH+WdZbrcAAAAASUVORK5CYII=',
      );
      const channel = MethodChannel('zibaexpress/seller_photo');
      var picks = 0, removals = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'backgroundRemovalAvailable') return true;
        if (call.method == 'pick') {
          picks++;
          return {'name': 'added.png', 'bytes': bytes};
        }
        expect(call.method, 'removeBackground');
        expect(call.arguments['bytes'], bytes);
        removals++;
        return bytes;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      await tester.pumpWidget(
        SellerLanguage(
          'en',
          0,
          (_) {},
          (_) {},
          child: MaterialApp(
            home: ProductPhotoStudio(photo: ProductPhoto('first.png', bytes)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byTooltip('Add image'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Take photo'), findsOneWidget);
        await tester.runAsync(() async {
          await tester.tap(find.text('Choose from gallery'));
          await tester.pump();
          await Future<void>.delayed(const Duration(milliseconds: 400));
        });
        await tester.pumpAndSettle();
      }
      expect(picks, 2);
      expect(find.byType(Image), findsNWidgets(3));
      await tester.ensureVisible(find.text('Remove background'));
      await tester.tap(find.text('Remove background'));
      await tester.pumpAndSettle();
      expect(removals, 1);
      expect(find.text('Cleaned image'), findsOneWidget);
      await tester.tap(find.byTooltip('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Cleaned image'), findsNothing);
      expect(find.byType(Image), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Save exports square composition without editing controls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAEUlEQVR4nGP4z8DwH4QZYAwAR8oH+WdZbrcAAAAASUVORK5CYII=',
    );
    ProductPhoto? exported;
    await tester.pumpWidget(
      SellerLanguage(
        'en',
        0,
        (_) {},
        (_) {},
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  exported = await Navigator.of(context).push<ProductPhoto>(
                    MaterialPageRoute(
                      builder: (_) => ProductPhotoStudio(
                        photo: ProductPhoto('red.png', bytes),
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    // Export must work even when the canvas is outside the visible viewport.
    await tester.drag(find.byType(ListView).first, const Offset(0, -1400));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save'));
    for (var i = 0; i < 20 && exported == null; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }
    expect(exported, isNotNull);
    await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(exported!.bytes);
      final image = (await codec.getNextFrame()).image;
      expect(image.width, 1600);
      expect(image.height, 1600);
      final pixels = await image.toByteData();
      final center = (800 * 1600 + 800) * 4;
      expect(pixels!.getUint8(center), 255);
      expect(pixels.getUint8(center + 1), 0);
      expect(pixels.getUint8(center + 2), 0);
      image.dispose();
      codec.dispose();
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
