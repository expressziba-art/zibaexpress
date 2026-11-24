import 'package:zibaexpress_sellers/seller_language.dart';
import 'package:zibaexpress_sellers/seller_pickup_reminders.dart';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zibaexpress_sellers/seller_business_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zibaexpress_sellers/main.dart';
import 'package:zibaexpress_sellers/seller_auth.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var requests = 0;
  late Completer<http.Response> response;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'https://example.supabase.co', publishableKey: 'test',
      authOptions: FlutterAuthClientOptions(pkceAsyncStorage: TestPkceStorage(),localStorage: EmptyLocalStorage(), autoRefreshToken: false, detectSessionInUri: false),
      httpClient: MockClient((request) { requests++; return response.future; }));
  });
  tearDownAll(() => Supabase.instance.dispose());
  testWidgets('Pickup manual and timer refresh never return a Future from setState', (tester) async {
    response = Completer<http.Response>()..complete(http.Response('{"orders":[]}',200));
    await tester.pumpWidget(MaterialApp(home: SellerLanguage('en',0,(_){},(_){},child: const Scaffold(body: SellerPickupReminders(store:{})))));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(tester.takeException(),isNull);
    await tester.pump(const Duration(minutes:1));
    await tester.pumpAndSettle();
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Startup failure offers retry and then opens app', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(MaterialApp(home: SellerStartup(
      initialize: () async { if (++attempts == 1) throw Exception('offline'); },
      ready: const Text('Store opened'),
    )));
    await tester.pumpAndSettle();
    expect(find.byType(FilledButton), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text('Store opened'), findsOneWidget);
    expect(attempts, 2);
  });
  testWidgets('Login rejects duplicate taps and shows server rejection', (tester) async {
    requests = 0;
    response = Completer<http.Response>();
    await tester.pumpWidget(const MaterialApp(home: SellerAuthScreen()));
    await tester.enterText(find.byType(TextFormField).at(0), 'seller@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'incorrect-password');
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    expect(requests, 1);
    response.complete(http.Response('{"code":"invalid_credentials","msg":"Invalid login credentials"}', 400));
    await tester.pumpAndSettle();
    expect(find.text('Invalid login credentials'), findsWidgets);
    expect(find.byType(FilledButton), findsOneWidget);
  });
  testWidgets('Wallet failure shows retry instead of a zero balance', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SellerBalanceCard(load: () async {
      if (++calls == 1) throw Exception('offline');
      return {'available': 25000};
    }))));
    await tester.pumpAndSettle();
    expect(find.text('Balance unavailable. Tap retry.'), findsWidgets);
    expect(find.text('0 IQD'), findsNothing);
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(find.text('25000 IQD'), findsOneWidget);
  });
  testWidgets('Recovery rejects mismatched passwords before network request', (tester) async {
    requests = 0;
    await tester.pumpWidget(const MaterialApp(home: SellerNewPassword()));
    await tester.enterText(find.byType(TextFormField).at(0), 'long-password');
    await tester.enterText(find.byType(TextFormField).at(1), 'different-password');
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(requests, 0);
  });
  testWidgets('Startup timeout retries without duplicate initialization', (tester) async {
    final completion = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: SellerStartup(initialize: () { calls++; return completion.future; }, ready: const Text('Ready'))));
    await tester.pump(const Duration(seconds: 21));
    await tester.pump();
    expect(find.byType(FilledButton), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(calls, 1);
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Ready'), findsOneWidget);
  });
  testWidgets('Resend email uses signup endpoint and enforces cooldown', (tester) async {
    requests = 0;
    response = Completer<http.Response>();
    await tester.pumpWidget(const MaterialApp(home: SellerAuthScreen()));
    await tester.enterText(find.byType(TextFormField).first, 'seller@example.com');
    await tester.ensureVisible(find.text('Resend confirmation email').first);
    await tester.tap(find.text('Resend confirmation email').first);
    await tester.pumpAndSettle();
    expect(requests, 1);
    response.complete(http.Response('{}', 200));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Resend confirmation email').first);
    await tester.tap(find.text('Resend confirmation email').first);
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(find.text('Wait a minute before requesting another email.'), findsWidgets);
  });

}

class TestPkceStorage extends GotrueAsyncStorage {
  final values = <String,String>{};
  @override
  Future<String?> getItem({required String key}) async => values[key];
  @override
  Future<void> setItem({required String key, required String value}) async { values[key] = value; }
  @override
  Future<void> removeItem({required String key}) async { values.remove(key); }
}
