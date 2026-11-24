import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress_sellers/background_removal_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(BackgroundRemovalService.channel, null);
  });
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test(
      '$platform uses native readiness and returns original alpha PNG bytes',
      () async {
        debugDefaultTargetPlatformOverride = platform;
        final png = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 1]);
        final calls = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(BackgroundRemovalService.channel, (
              call,
            ) async {
              calls.add(call.method);
              if (call.method == 'backgroundRemovalAvailable') return true;
              expect(call.arguments['bytes'], [1, 2, 3]);
              return png;
            });
        expect(
          await BackgroundRemovalService().remove(
            Uint8List.fromList([1, 2, 3]),
          ),
          png,
        );
        expect(calls, ['backgroundRemovalAvailable', 'removeBackground']);
      },
    );
  }
  test('Unavailable model does not process or modify original', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(BackgroundRemovalService.channel, (
          call,
        ) async {
          expect(call.method, 'backgroundRemovalAvailable');
          return false;
        });
    final source = Uint8List.fromList([1]);
    await expectLater(
      BackgroundRemovalService().remove(source),
      throwsA(
        isA<PlatformException>().having(
          (e) => e.code,
          'code',
          'model_unavailable',
        ),
      ),
    );
    expect(source, [1]);
  });
  test('Old iOS and missing native bridge return recoverable errors', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await expectLater(
      BackgroundRemovalService().remove(Uint8List.fromList([1])),
      throwsA(
        isA<PlatformException>().having((e) => e.code, 'code', 'unsupported'),
      ),
    );
  });
}
