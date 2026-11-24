import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zibaexpress/features/return_request.dart';
import 'package:zibaexpress/core/strings.dart';
import 'customer_flow_test.dart' show harness;

void main() {
 for(final status in ['approved','rejected']){
  for(final l in ['en','ar','ckb']){
   testWidgets('Order summary shows $status decision and note in $l',(tester)async{
    tester.view.physicalSize=const Size(320,700);tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:ReturnUpdateSummary(order:{'return_requests':{'status':status,'customer_note':'Your collection is scheduled tomorrow.'}},language:l))));
    await tester.pumpAndSettle();
    expect(find.text(tr(l,'return_$status')),findsOneWidget);
    expect(find.textContaining('Your collection is scheduled tomorrow.'),findsOneWidget);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:ReturnUpdateSummary(order:{'return_requests':{'status':status,'customer_note':'Updated customer note'}},language:l))));
    await tester.pumpAndSettle();
    expect(find.textContaining('Updated customer note'),findsOneWidget);
    expect(tester.takeException(),isNull);
   });
  }
 }

 for(final l in ['en','ar','ckb']) {
 testWidgets('Collection arrangements and customer note render in $l',(tester) async {
  tester.view.physicalSize=const Size(320,700);tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(harness(Scaffold(body:SingleChildScrollView(child:ReturnRequestPanel(language:l,order:{
   'id':'order','status':'delivered','return_requests':{'status':'collection_scheduled','reason':'Changed my mind','customer_note':'Collection tomorrow morning'},
  }))),l));
  await tester.pumpAndSettle();
  expect(find.text(tr(l,'return_collection_scheduled')),findsOneWidget);
  expect(find.text('Collection tomorrow morning'),findsOneWidget);
  expect(tester.takeException(),isNull);
 });
 }

 testWidgets('Saved request shows server date, reason and status',(tester) async {
  await tester.pumpWidget(harness(const Scaffold(body:ReturnRequestPanel(language:'en',order:{
   'id':'order','status':'delivered','return_requests':{'status':'approved','reason':'Changed my mind','created_at':'2026-10-31T10:00:00Z'},
  })),'en'));
  await tester.pumpAndSettle();
  expect(find.text('Changed my mind'),findsOneWidget);
  expect(find.text('Return approved'),findsOneWidget);
  expect(find.textContaining('Requested on:'),findsOneWidget);
  expect(tester.takeException(),isNull);
 });

  for (final embedded in [
    <String,dynamic>{'id':'return-1','status':'requested'},
    <dynamic>[<String,dynamic>{'id':'return-1','status':'requested'}],
  ]) {
    testWidgets('Existing return renders for ${embedded.runtimeType} relation shape', (tester) async {
      await tester.pumpWidget(harness(Scaffold(body:ReturnRequestPanel(order:{
        'id':'sample','status':'delivered','return_requests':embedded,
      },language:'en')),'en'));
      await tester.pumpAndSettle();
      expect(tester.takeException(),isNull);
      expect(find.text('Request submitted'),findsOneWidget);
      expect(find.text('Request a return'),findsNothing);
    });
  }

  for (final l in ['en', 'ar', 'ckb']) {
    testWidgets(
      'Delivered order accepts an optional reason and shows request status in $l',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        String? submitted;
        await tester.pumpWidget(
          harness(
            Scaffold(
              body: SingleChildScrollView(
                child: ReturnRequestPanel(
                  order: {'id': 'sample', 'status': 'delivered'},
                  language: l,
                  submitRequest: (reason) async {
                    submitted = reason;
                  },
                ),
              ),
            ),
            l,
          ),
        );
        await tester.tap(find.text(tr(l, 'requestReturn')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(tr(l, 'submitReturn')));
        await tester.tap(find.text(tr(l, 'submitReturn')));
        await tester.pumpAndSettle();
        expect(submitted, '');
        expect(find.text(tr(l, 'return_requested')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('Expired server response is visible and does not claim success', (
    tester,
  ) async {
    await tester.pumpWidget(
      harness(
        Scaffold(
          body: ReturnRequestPanel(
            order: {'id': 'sample', 'status': 'delivered'},
            language: 'en',
            submitRequest: (_) async {
              throw const PostgrestException(message: 'Return window expired');
            },
          ),
        ),
        'en',
      ),
    );
    await tester.tap(find.text('Request a return'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit return request'));
    await tester.pumpAndSettle();
    expect(find.text(tr('en', 'returnExpired')), findsOneWidget);
    expect(find.text('Request submitted'), findsNothing);
  });
  testWidgets('Undelivered order has no return button', (tester) async {
    await tester.pumpWidget(
      harness(
        const Scaffold(
          body: ReturnRequestPanel(
            order: {'id': 'sample', 'status': 'placed'},
            language: 'en',
          ),
        ),
        'en',
      ),
    );
    expect(find.text('Request a return'), findsNothing);
  });
}
