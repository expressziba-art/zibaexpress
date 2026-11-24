// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;

Future<bool> saveWalletStatement(String content, String filename) async {
  final url = html.Url.createObjectUrlFromBlob(
    html.Blob(['\uFEFF$content'], 'text/csv;charset=utf-8'),
  );
  final anchor = html.AnchorElement(href: url)..download = filename;
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future.delayed(
    const Duration(seconds: 30),
    () => html.Url.revokeObjectUrl(url),
  );
  return true;
}
