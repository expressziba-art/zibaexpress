
import 'package:flutter/services.dart';

class ProductPhoto {
  const ProductPhoto(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

Future<ProductPhoto?> chooseProductPhoto({
  bool video = false,
  bool camera = false,
}) async {
  final result = await const MethodChannel('zibaexpress/seller_photo')
      .invokeMapMethod<String, dynamic>('pick', {
        'video': video,
        'camera': camera,
      });
  return result == null
      ? null
      : ProductPhoto(result['name'] as String, result['bytes'] as Uint8List);
}
