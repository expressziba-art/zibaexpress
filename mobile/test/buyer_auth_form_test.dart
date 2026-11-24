import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/store.dart';
import 'package:zibaexpress/features/buyer_auth.dart';

class _English extends LocaleState {
  @override
  String build() => 'en';
}

void main() {
  testWidgets(
    'Phone login has password and phone recovery validates confirmation',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [localeProvider.overrideWith(_English.new)],
          child: const MaterialApp(home: BuyerAuthScreen()),
        ),
      );
      await tester.tap(find.text('Phone'));
      await tester.pumpAndSettle();
      expect(find.text('Password'), findsOneWidget);
      await tester.ensureVisible(find.text('Forgot password?'));
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm password'), findsOneWidget);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '07501234567');
      await tester.enterText(fields.at(1), 'new-password');
      await tester.enterText(fields.at(2), 'different');
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match'), findsOneWidget);
    },
  );
  testWidgets(
    'Buyer can open registration, validate passwords and return to sign in',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [localeProvider.overrideWith(_English.new)],
          child: const MaterialApp(home: BuyerAuthScreen()),
        ),
      );
      final create = find.text('New here? Create an account');
      await tester.scrollUntilVisible(
        create,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(create);
      await tester.pumpAndSettle();
      final inputs = find.byType(TextFormField);
      await tester.ensureVisible(inputs.first);
      await tester.enterText(inputs.at(0), 'Test Buyer');
      await tester.enterText(inputs.at(1), 'buyer@example.com');
      await tester.enterText(inputs.at(2), 'password123');
      await tester.enterText(inputs.at(3), 'different');
      final submit = find.byType(FilledButton);
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Forgot password?'), findsOneWidget);
    },
  );
}
