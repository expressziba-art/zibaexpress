import 'package:flutter/services.dart';

Future<bool> saveWalletStatement(String content, String filename) async =>
    await const MethodChannel('zibaexpress/seller_photo').invokeMethod<bool>(
      'saveStatement',
      {'content': content, 'filename': filename},
    ) ??
    false;
