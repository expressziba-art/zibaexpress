import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress_sellers/photo_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('zibaexpress/seller_photo');
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
  test('Camera requests full photo capture and returns picked bytes', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'pick');
      expect(call.arguments, {'video': false, 'camera': true});
      return {'name': 'capture.jpg', 'bytes': Uint8List.fromList([1, 2, 3])};
    });
    final photo = await chooseProductPhoto(camera: true);
    expect(photo!.name, 'capture.jpg');
    expect(photo.bytes, [1, 2, 3]);
  });
  test('Cancelling the video picker returns no upload', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.arguments, {'video': true, 'camera': false});
      return null;
    });
    expect(await chooseProductPhoto(video: true), isNull);
  });
}
