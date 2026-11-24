import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/sorani_localizations.dart';
import 'package:zibaexpress/core/strings.dart';

void main() {
  for (final language in ['en', 'ar', 'ckb']) {
    testWidgets(
      '$language has a usable framework locale and correct direction',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            supportedLocales: const [Locale('en'), Locale('ar'), Locale('ckb')],
            localizationsDelegates: const [
              SoraniMaterialDelegate(),
              SoraniWidgetsDelegate(),
              SoraniCupertinoDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  expect(
                    Directionality.of(context),
                    language == 'en' ? TextDirection.ltr : TextDirection.rtl,
                  );
                  return Text(tr(language, 'home'));
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(tr(language, 'home')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
