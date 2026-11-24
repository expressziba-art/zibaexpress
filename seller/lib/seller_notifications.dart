import 'dart:async';

import 'package:ziba_chat/ziba_chat.dart';
import 'package:flutter/material.dart';

import 'seller_auth.dart';
import 'seller_language.dart';
import 'seller_orders.dart';
import 'seller_product_editor.dart';
import 'seller_questions.dart';

class SellerNotificationBell extends StatefulWidget {
  const SellerNotificationBell({super.key, required this.store});
  final Json store;
  @override
  State<SellerNotificationBell> createState() => _SellerNotificationBellState();
}

class _SellerNotificationBellState extends State<SellerNotificationBell> {
  Timer? poll;
  ChatLive? live;
  StreamSubscription<String>? reads;
  int unread = 0;
  bool loading = false;
  @override
  void initState() {
    super.initState();
    refresh();
    live = ChatLive(db, refresh, seller: true);
    reads = chatReadEvents.stream.listen((_) => refresh());
    poll = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    try {
      final count = await db
          .from('seller_notifications')
          .count()
          .eq('seller_id', db.auth.currentUser!.id)
          .isFilter('read_at', null)
          .timeout(const Duration(seconds: 20));
      if (mounted) setState(() => unread = count);
    } catch (_) {
      /* The inbox displays connection errors with retry. */
    } finally {
      loading = false;
    }
  }

  @override
  void dispose() {
    live?.dispose();
    reads?.cancel();
    poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: SellerLanguage.translate(context, 'Notifications'),
    icon: Badge(
      isLabelVisible: unread > 0,
      label: Text(unread > 99 ? '99+' : '$unread'),
      child: const Icon(Icons.notifications_outlined, color: Colors.white),
    ),
    onPressed: () async {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SellerNotifications(store: widget.store),
        ),
      );
      if (mounted) refresh();
    },
  );
}

class SellerNotifications extends StatefulWidget {
  const SellerNotifications({
    super.key,
    required this.store,
    this.notificationId,
  });
  final String? notificationId;
  final Json store;
  @override
  State<SellerNotifications> createState() => _SellerNotificationsState();
}

class _SellerNotificationsState extends State<SellerNotifications> {
  late Future<List<Json>> inbox = load();
  String? opening;
  @override
  void initState() {
    super.initState();
    final id = widget.notificationId;
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final note = await db
              .from('seller_notifications')
              .select()
              .eq('id', id)
              .single()
              .timeout(const Duration(seconds: 20));
          if (mounted) await open(note);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: SellerText(
                  'Could not open this update. Please try again.',
                ),
              ),
            );
          }
        }
      });
    }
  }

  Future<List<Json>> load() async => await db
      .from('seller_notifications')
      .select()
      .eq('seller_id', db.auth.currentUser!.id)
      .isFilter('read_at', null)
      .order('created_at', ascending: false)
      .limit(100)
      .timeout(const Duration(seconds: 25));
  void refresh() => setState(() {
    inbox = load();
  });
  Future<void> open(Json notification) async {
    if (opening != null) return;
    setState(() => opening = notification['id']);
    try {
      Widget destination;
      switch (notification['kind']) {
        case 'order':
          final result = await db
              .rpc(
                'seller_orders',
                params: {'p_order': notification['target_id']},
              )
              .timeout(const Duration(seconds: 25));
          final rows = result['orders'] as List;
          if (rows.isEmpty) throw StateError('Order unavailable');
          destination = SellerOrderDetails(
            order: Map<String, dynamic>.from(rows.first),
            store: widget.store,
          );
        case 'product':
          final product = await db
              .from('seller_product_submissions')
              .select()
              .eq('id', notification['target_id'])
              .single()
              .timeout(const Duration(seconds: 25));
          destination = SellerProductEditor(product: product);
        default:
          destination = SellerQuestions(questionId: notification['target_id']);
      }
      await db
          .rpc('read_seller_notification', params: {'p_id': notification['id']})
          .timeout(const Duration(seconds: 25));
      if (!mounted) return;
      refresh();
      await Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => destination));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: SellerText(
              'Could not open this update. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => opening = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const SellerText('Notifications'),
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List<Json>>(
      future: inbox,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SellerText('Could not load notifications.'),
                TextButton(
                  onPressed: refresh,
                  child: const SellerText('Retry'),
                ),
              ],
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.data!.isEmpty) {
          return const Center(child: SellerText('You are all caught up'));
        }
        return RefreshIndicator(
          onRefresh: () async {
            refresh();
            try {
              await inbox;
            } catch (_) {}
          },
          child: ListView(
            children: [
              for (final row in snapshot.data!)
                ListTile(
                  leading: Icon(
                    row['kind'] == 'order'
                        ? Icons.shopping_bag_outlined
                        : row['kind'] == 'product'
                        ? Icons.inventory_2_outlined
                        : Icons.mail_outline,
                  ),
                  title: SellerText(row['title']),
                  subtitle: Text(
                    '${DateTime.parse(row['created_at']).toLocal()}'
                        .split('.')
                        .first,
                  ),
                  trailing: opening == row['id']
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: opening == null ? () => open(row) : null,
                ),
            ],
          ),
        );
      },
    ),
  );
}
