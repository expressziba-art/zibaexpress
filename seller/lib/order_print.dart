import 'package:flutter/services.dart';

Future<void> printSellerDocument(String document, String title) async {
  await const MethodChannel('zibaexpress/seller_photo')
      .invokeMethod('print', {'html': document, 'title': title});
}
