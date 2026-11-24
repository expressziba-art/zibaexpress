import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Both implementations process bytes locally and return an uncropped alpha PNG.
class BackgroundRemovalService {
  static const channel = MethodChannel('zibaexpress/seller_photo');
  static bool get supportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<Uint8List> remove(Uint8List source) async {
    if (!supportedPlatform) {
      throw PlatformException(code: 'unsupported');
    }
    if (source.isEmpty || source.length > 5242880) {
      throw PlatformException(code: 'photo');
    }
    try {
      final available = await channel
          .invokeMethod<bool>('backgroundRemovalAvailable')
          .timeout(const Duration(seconds: 15));
      if (available != true) {
        // Android begins model installation; originals remain editable while unavailable.
        throw PlatformException(code: 'model_unavailable');
      }
      final result = await channel
          .invokeMethod<Uint8List>('removeBackground', {'bytes': source})
          .timeout(const Duration(seconds: 90));
      if (result == null ||
          result.length < 8 ||
          !listEquals(result.sublist(0, 8), [
            137,
            80,
            78,
            71,
            13,
            10,
            26,
            10,
          ])) {
        throw PlatformException(code: 'segment');
      }
      return result;
    } on MissingPluginException {
      throw PlatformException(code: 'unsupported');
    } on TimeoutException {
      throw PlatformException(code: 'timeout');
    }
  }
}
