import 'dart:typed_data';

/// Retains the exact object key and bytes across retries, including lost responses.
class SellerPendingUpload {
  SellerPendingUpload({
    required this.path,
    required this.bytes,
    required this.mime,
    required this.video,
  });
  final String path, mime;
  final Uint8List bytes;
  final bool video;
  bool sending = false;
  bool complete = false;
  Future<bool> send({
    required Future<void> Function() upload,
    required Future<bool> Function() alreadyStored,
  }) async {
    if (sending || complete) return false;
    sending = true;
    try {
      try {
        await upload();
      } catch (_) {
        // A server can store a file even if its response is lost. Never duplicate it.
        if (!await alreadyStored()) rethrow;
      }
      complete = true;
      return true;
    } finally {
      sending = false;
    }
  }
}
