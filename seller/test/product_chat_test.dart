import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:ziba_chat/chat_drafts.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:ziba_chat/voice_message.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ziba_chat/ziba_chat.dart';

void main() {
  testWidgets(
    'Voice bubbles fit narrow screens and show actual sent/read state',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      late SupabaseClient client;
      await tester.runAsync(() async {
        client = SupabaseClient('https://example.supabase.co', 'test');
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'chat.wave.v1.null.voice.wav',
        jsonEncode(List.filled(48, 0.5)),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                VoiceMessageBubble(
                  client: client,
                  path: 'voice.wav',
                  seconds: 21,
                  language: 'en',
                  mine: true,
                  timestamp: '2026-11-21T10:00:00Z',
                  read: true,
                ),
                VoiceMessageBubble(
                  client: client,
                  path: 'voice.wav',
                  seconds: 21,
                  language: 'ar',
                  mine: false,
                  timestamp: '2026-11-21T10:00:00Z',
                  read: false,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.done_all), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(client.dispose);
    },
  );
  test(
    'Waveform is derived from real samples, preserving silence and peaks',
    () {
      final pcm = Uint8List(128);
      final data = ByteData.sublistView(pcm);
      for (var i = 32; i < 64; i++) {
        data.setInt16(i * 2, 16384, Endian.little);
      }
      final peaks = wavPeaks(voiceWav(pcm), count: 2);
      expect(peaks, [0, 0.5]);
      expect(() => wavPeaks(Uint8List(2)), throwsFormatException);
    },
  );
  testWidgets('Live refresh coalesces bursts and stops after disposal', (
    tester,
  ) async {
    late SupabaseClient client;
    await tester.runAsync(() async {
      client = SupabaseClient('https://example.supabase.co', 'test');
    });
    var refreshes = 0;
    final live = ChatLive(client, () => refreshes++);
    live.schedule();
    live.schedule();
    live.schedule();
    await tester.pump(const Duration(milliseconds: 151));
    expect(refreshes, 1);
    live.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 151));
    expect(refreshes, 2);
    live.schedule();
    live.dispose();
    await tester.pump(const Duration(seconds: 1));
    expect(refreshes, 2);
    await tester.runAsync(client.dispose);
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  test(
    'Drafts survive a new store instance and stay isolated by account',
    () async {
      final draft = ChatDraftStore('test', 'buyer', 'thread');
      await draft.write({'text': 'First'});
      await draft.write({'text': 'Latest', 'operation': 'stable-retry-id'});
      expect(
        (await ChatDraftStore('test', 'buyer', 'thread').read())?['text'],
        'Latest',
      );
      expect(await ChatDraftStore('test', 'seller', 'thread').read(), isNull);
      await draft.write(null);
      expect(await draft.read(), isNull);
    },
  );
  test('Voice WAV clamps recording to two minutes and writes valid length', () {
    final wav = voiceWav(Uint8List(4000001));
    final header = ByteData.sublistView(wav);
    expect(wav.length, 3840044);
    expect(header.getUint32(40, Endian.little), 3840000);
    expect(header.getUint32(24, Endian.little), 16000);
    expect(String.fromCharCodes(wav.take(4)), 'RIFF');
  });
  testWidgets(
    'Failed send retains payload and retries the same operation without duplicate taps',
    (tester) async {
      final requests = <Map<String, dynamic>>[];
      final response = Completer<http.Response>();
      late SupabaseClient client;
      await tester.runAsync(() async {
        client = SupabaseClient(
          'https://example.supabase.co',
          'test',
          httpClient: MockClient((r) async {
            if (r.url.path.endsWith('/product_conversations')) {
              return http.Response(
                '{"product_snapshot":{"name":{"en":"Test product","ar":"منتج تجريبي"},"price":200000}}',
                200,
                request: r,
                headers: {'content-type': 'application/json'},
              );
            }
            if (r.url.path.endsWith('/products')) {
              return http.Response('null', 200, request: r);
            }
            if (r.url.path.endsWith('open_product_conversation')) {
              return http.Response(
                '"thread"',
                200,
                request: r,
                headers: {'content-type': 'application/json'},
              );
            }
            if (r.url.path.endsWith('send_product_message')) {
              requests.add(jsonDecode(r.body) as Map<String, dynamic>);
              return requests.length == 1
                  ? response.future.then(
                      (value) => http.Response(
                        value.body,
                        value.statusCode,
                        request: r,
                      ),
                    )
                  : http.Response(
                      '"message"',
                      200,
                      request: r,
                      headers: {'content-type': 'application/json'},
                    );
            }
            return http.Response(
              '[]',
              200,
              request: r,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
      });
      await tester.pumpWidget(
        MaterialApp(
          home: ProductChat(
            client: client,
            language: 'en',
            productId: 'product',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Test product'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Is the item repaired?');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      expect(requests.length, 1);
      response.complete(http.Response('{"message":"offline"}', 503));
      await tester.pumpAndSettle();
      expect(find.text('Is the item repaired?'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          home: ProductChat(
            client: client,
            language: 'en',
            productId: 'product',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Is the item repaired?'), findsOneWidget);
      await tester.tap(find.byTooltip('Retry').last);
      await tester.pumpAndSettle();
      expect(requests.length, 2);
      expect(requests[0], requests[1]);
      expect(find.text('Is the item repaired?'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(client.dispose);
    },
  );
  testWidgets('Large Arabic message fits a narrow chat screen', (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late SupabaseClient client;
    await tester.runAsync(() async {
      client = SupabaseClient(
        'https://example.supabase.co',
        'test',
        httpClient: MockClient((r) async {
          if (r.url.path.endsWith('/product_conversations')) {
            return http.Response(
              '{"product_snapshot":{"name":{"en":"Test product","ar":"منتج تجريبي"},"price":200000}}',
              200,
              request: r,
              headers: {'content-type': 'application/json'},
            );
          }
          if (r.url.path.endsWith('/products')) {
            return http.Response('null', 200, request: r);
          }
          if (r.url.path.endsWith('open_product_conversation')) {
            return http.Response(
              '"thread"',
              200,
              request: r,
              headers: {'content-type': 'application/json'},
            );
          }
          if (r.url.path.endsWith('read_product_messages')) {
            return http.Response('', 204, request: r);
          }
          return http.Response(
            jsonEncode([
              {
                'id': 'm',
                'sender_id': 'buyer',
                'body': 'هل هذا المنتج متوفر وهل يمكن توصيله إلى عنواني؟ ' * 5,
                'created_at': '2026-11-19T10:00:00Z',
                'read_at': null,
                'image': null,
              },
            ]),
            200,
            request: r,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(1.6)),
          child: Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
        home: ProductChat(client: client, language: 'ar', productId: 'product'),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(client.dispose);
  });
}
