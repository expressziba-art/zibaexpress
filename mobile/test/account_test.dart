import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/strings.dart';
import 'package:zibaexpress/features/account_hub.dart';
import 'package:zibaexpress/features/account_preview_state.dart';
import 'customer_flow_test.dart' show harness;
import 'storefront_test.dart' show TestLocale;

void main() {
  for (final language in ['en', 'ar', 'ckb']) {
    testWidgets('Account sections fit phone width in $language', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      TestLocale.language = language;
      await tester.pumpWidget(harness(const AccountHub(), language));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final key in ['savedAddresses', 'orders', 'profile']) {
        final chip = find.widgetWithText(ChoiceChip, tr(language, key));
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView), const Offset(0, 700));
        await tester.pumpAndSettle();
      }
    });
  }
  testWidgets('Profile form validates email and updates the preview only', (
    tester,
  ) async {
    TestLocale.language = 'en';
    await tester.pumpWidget(harness(const AccountHub(), 'en'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == 'Edit profile',
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Sample Tester');
    await tester.enterText(find.byType(TextFormField).at(1), 'invalid');
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'tester@example.com',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Sample Tester'), findsWidgets);
    expect(find.text('tester@example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Address editor validates missing fields and adds a sample address',
    (tester) async {
      TestLocale.language = 'en';
      await tester.pumpWidget(harness(const AccountHub(), 'en'));
      await tester.pumpAndSettle();
      final chip = find.widgetWithText(ChoiceChip, 'Saved addresses');
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      final add = find.widgetWithText(FilledButton, 'Add address');
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Save changes');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Please complete this field'), findsWidgets);
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'Sample district',
      );
      await tester.enterText(
        find.byType(TextFormField).at(3),
        'Sample street 2',
      );
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AccountHub)),
      );
      expect(container.read(accountPreviewProvider).addresses.length, 2);
      expect(tester.takeException(), isNull);
    },
  );
  test(
    'Address editing preserves identity and default selection remains valid',
    () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(accountPreviewProvider.notifier);
      const a = PreviewAddress(
        id: 'second',
        kind: 'workAddress',
        name: 'Sample',
        phone: '07500000000',
        city: 'duhok',
        neighborhood: 'Area',
        street: 'Street',
      );
      controller.saveAddress(a);
      controller.setDefault(a.id);
      expect(container.read(accountPreviewProvider).defaultId, 'second');
      controller.saveAddress(
        const PreviewAddress(
          id: 'second',
          kind: 'workAddress',
          name: 'Edited sample',
          phone: '07500000000',
          city: 'duhok',
          neighborhood: 'Area',
          street: 'Street 2',
        ),
      );
      expect(container.read(accountPreviewProvider).addresses.length, 2);
      controller.removeAddress('second');
      expect(container.read(accountPreviewProvider).defaultId, 'sample-home');
      controller.removeAddress('sample-home');
      expect(container.read(accountPreviewProvider).defaultId, isNull);
      expect(container.read(accountPreviewProvider).addresses, isEmpty);
    },
  );
  test('Notification preferences are isolated in preview state', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(accountPreviewProvider.notifier).notifications(offers: true);
    expect(container.read(accountPreviewProvider).offers, isTrue);
    expect(container.read(accountPreviewProvider).orderUpdates, isTrue);
  });
}
