import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/system_navigation_area.dart';

void main() {
  testWidgets('Reserves navigation inset once and preserves top inset', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.only(top: 24, bottom: 48),
            viewPadding: EdgeInsets.only(top: 24, bottom: 48),
          ),
          child: SystemNavigationArea(
            color: Colors.black,
            child: Builder(
              builder: (context) {
                expect(MediaQuery.paddingOf(context).bottom, 0);
                expect(MediaQuery.paddingOf(context).top, 24);
                return const SafeArea(
                  top: false,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: SizedBox(key: Key('action'), width: 100, height: 48),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    expect(tester.getBottomLeft(find.byKey(const Key('action'))).dy, 552);
  });
}
