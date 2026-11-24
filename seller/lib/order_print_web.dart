// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;

Future<void> printSellerDocument(String document, String title) async {
  final url = html.Url.createObjectUrlFromBlob(
    html.Blob([
      document.replaceFirst(
        '</body>',
        '<script>window.onload=()=>window.print();</script></body>',
      ),
    ], 'text/html'),
  );
  html.window.open(url, '_blank');
  Future.delayed(
    const Duration(minutes: 5),
    () => html.Url.revokeObjectUrl(url),
  );
}
