import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// RLS remains authoritative. Events only trigger a fresh authorized query.
/// The SDK retries disconnected channels; resume/rejoin catches missed events.
class ChatLive with WidgetsBindingObserver {
  ChatLive(
    this.client,
    this.refresh, {
    String? conversation,
    bool seller = false,
  }) {
    final user = client.auth.currentUser?.id;
    if (user == null) return;
    WidgetsBinding.instance.addObserver(this);
    channel = client.channel('chat-live-${const Uuid().v4()}');
    if (conversation != null) {
      channel!.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'product_messages',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'conversation_id',
          value: conversation,
        ),
        callback: (_) => schedule(),
      );
    } else {
      channel!.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'product_messages',
        callback: (_) => schedule(),
      );
      channel!.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: seller ? 'seller_notifications' : 'notifications',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: seller ? 'seller_id' : 'user_id',
          value: user,
        ),
        callback: (_) => schedule(),
      );
    }
    channel!.subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        if (joined) schedule();
        joined = true;
      }
    });
  }
  final SupabaseClient client;
  final VoidCallback refresh;
  RealtimeChannel? channel;
  Timer? debounce;
  bool joined = false, disposed = false;
  void schedule() {
    if (disposed) return;
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 150), () {
      if (!disposed) refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) schedule();
  }

  void dispose() {
    disposed = true;
    debounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    final active = channel;
    if (active != null) unawaited(client.removeChannel(active));
  }
}
