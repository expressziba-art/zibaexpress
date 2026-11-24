import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziba_chat/message_input.dart';

void main() {
  testWidgets(
    'Narrow input supports emojis, attachments, camera and multiline above keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = TextEditingController();
      var attachments = 0, camera = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const Expanded(child: SizedBox()),
                MessageInput(
                  controller: controller,
                  enabled: true,
                  hint: 'Message',
                  onAttach: () => attachments++,
                  onCamera: () => camera++,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Attachments'));
      await tester.tap(find.byTooltip('Camera'));
      expect(attachments, 1);
      expect(camera, 1);
      await tester.tap(find.byTooltip('Emoji'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('😀'));
      await tester.pumpAndSettle();
      expect(controller.text, '😀');
      await tester.enterText(
        find.byType(TextField),
        'First line\nSecond line\nThird line',
      );
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      await tester.pump();
      expect(
        tester.getBottomRight(find.byType(MessageInput)).dy,
        lessThanOrEqualTo(390),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      tester.view.resetViewInsets();
    },
  );
}
