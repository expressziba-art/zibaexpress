// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'photo_picker.dart' show ProductPhoto;
export 'photo_picker.dart' show ProductPhoto;

Future<ProductPhoto?> chooseProductPhoto({
  bool video = false,
  bool camera = false,
}) async {
  final input = html.FileUploadInputElement()
    ..accept = video
        ? 'video/mp4,video/webm'
        : 'image/jpeg,image/png,image/webp';
  if (camera) input.setAttribute('capture', 'environment');
  final selection = Completer<html.File?>();
  input.onChange.first.then(
    (_) => selection.complete(input.files?.firstOrNull),
  );
  input.addEventListener('cancel', (_) {
    if (!selection.isCompleted) selection.complete(null);
  });
  input.click();
  final file = await selection.future;
  if (file == null) return null;
  if (file.size > (video ? 26214400 : 5242880)) {
    throw const FormatException(
      'Photos must be under 5 MB; videos under 25 MB.',
    );
  }
  final reader = html.FileReader();
  final loaded = reader.onLoadEnd.first;
  reader.readAsArrayBuffer(file);
  await loaded;
  return ProductPhoto(file.name, reader.result as Uint8List);
}
