import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress_sellers/seller_back_guard.dart';
import 'package:zibaexpress_sellers/seller_language.dart';
import 'package:zibaexpress_sellers/seller_product_preview.dart';

Widget app(Widget child) =>
    MaterialApp(home: SellerLanguage('ar', 0, (_) {}, (_) {}, child: child));
void main() {
  testWidgets('Back first returns Home, then requires two presses to exit', (
    tester,
  ) async {
    var home = false;
    var exited = false;
    await tester.pumpWidget(
      app(
        StatefulBuilder(
          builder: (context, setState) => SellerBackGuard(
            home: home,
            onHome: () => setState(() => home = true),
            onExit: () => exited = true,
            child: const Scaffold(body: Text('Store')),
          ),
        ),
      ),
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(home, true);
    expect(exited, false);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exited, false);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exited, true);
  });
  testWidgets('Long product titles fit two columns with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      app(
        Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: SingleChildScrollView(
              child: SellerProductGrid(
                rows: List.generate(
                  4,
                  (i) => {
                    'id': '$i',
                    'name': 'منتج طويل الاسم مناسب للاستخدام اليومي والحياة العصرية',
                    'price': 200000,
                    'status': 'approved',
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
