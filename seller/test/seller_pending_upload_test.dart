import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:zibaexpress_sellers/seller_pending_upload.dart';

void main() {
  SellerPendingUpload pending() => SellerPendingUpload(
    path: 'seller/photo.jpg',
    bytes: Uint8List.fromList([1, 2, 3]),
    mime: 'image/jpeg',
    video: false,
  );
  test('failed upload retains data and can retry once', () async {
    final item = pending();
    await expectLater(
      item.send(
        upload: () async => throw StateError('offline'),
        alreadyStored: () async => false,
      ),
      throwsStateError,
    );
    expect(item.sending, false);
    expect(item.complete, false);
    expect(item.bytes, [1, 2, 3]);
    expect(
      await item.send(upload: () async {}, alreadyStored: () async => false),
      true,
    );
    expect(
      await item.send(
        upload: () async => fail('duplicate'),
        alreadyStored: () async => false,
      ),
      false,
    );
  });
  test('lost response recognizes stored file', () async {
    final item = pending();
    expect(
      await item.send(
        upload: () async => throw StateError('lost response'),
        alreadyStored: () async => true,
      ),
      true,
    );
    expect(item.complete, true);
  });
  test('repeated taps cannot start concurrent uploads', () async {
    final item = pending();
    final gate = Completer<void>();
    final first = item.send(
      upload: () => gate.future,
      alreadyStored: () async => false,
    );
    expect(
      await item.send(
        upload: () async => fail('duplicate'),
        alreadyStored: () async => false,
      ),
      false,
    );
    gate.complete();
    expect(await first, true);
  });
}
