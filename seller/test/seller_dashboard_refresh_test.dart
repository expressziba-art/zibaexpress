import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress_sellers/seller_business_dashboard.dart';
import 'package:zibaexpress_sellers/seller_language.dart';

void main() {
  testWidgets(
    'Dashboard refresh waits without returning a Future to setState',
    (tester) async {
      final requests = <Completer<Map<String, dynamic>>>[];
      await tester.pumpWidget(
        MaterialApp(
          home: SellerLanguage(
            'en',
            0,
            (_) {},
            (_) {},
            child: Scaffold(
              body: SellerBusinessDashboard(
                storeName: 'Test',
                onProducts: () {},
                onOrders: () {},
                onAddProduct: () {},
                loadDashboard: () {
                  final request = Completer<Map<String, dynamic>>();
                  requests.add(request);
                  return request.future;
                },
              ),
            ),
          ),
        ),
      );
      final dynamic state = tester.state(find.byType(SellerBusinessDashboard));
      final Future<void> refresh = state.refresh();
      await tester.pump();
      expect(requests, hasLength(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      requests[0].complete({});
      requests[1].complete({});
      await refresh;
      await tester.pump();
      await state.refresh();
      expect(requests, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );
}
