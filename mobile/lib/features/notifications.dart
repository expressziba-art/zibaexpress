import '../core/appearance.dart';
import 'order_details.dart';
import 'package:ziba_chat/ziba_chat.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/store.dart';
import '../core/push_service.dart';
import '../core/strings.dart';
import '../core/brand.dart';
import '../core/feedback_widgets.dart';

final customerNotificationsProvider = FutureProvider.autoDispose<List<Json>>((
  ref,
) async {
  ref.watch(sessionProvider);
  final reads = chatReadEvents.stream.listen((_) => ref.invalidateSelf());
  ref.onDispose(reads.cancel);
  final live = ChatLive(db, ref.invalidateSelf);
  ref.onDispose(live.dispose);
  if (ref.watch(demoModeProvider) || db.auth.currentUser == null) return [];
  return await db
      .from('notifications')
      .select()
      .eq('user_id', db.auth.currentUser!.id)
      .isFilter('read_at', null)
      .order('created_at', ascending: false)
      .limit(100)
      .timeout(const Duration(seconds: 15));
});
final notificationMessenger = GlobalKey<ScaffoldMessengerState>();
String notificationText(Json row, String l) => row['return_status'] is String
    ? '#ZE-${row['order_number']}: ${tr(l, 'return_${row['return_status']}')}'
    : row['order_status'] is String
    ? '${row['order_number'] == null ? tr(l, 'orderUpdates') : '#ZE-${row['order_number']}'}: ${tr(l, row['order_status'] as String)}'
    : localized(row['title'], l);

class OrderUpdatesMonitor extends ConsumerStatefulWidget {
  final Widget child;
  final void Function(Json row) openNotification;
  const OrderUpdatesMonitor({
    super.key,
    required this.child,
    required this.openNotification,
  });
  @override
  ConsumerState<OrderUpdatesMonitor> createState() => _MonitorState();
}

class _MonitorState extends ConsumerState<OrderUpdatesMonitor>
    with WidgetsBindingObserver {
  Timer? timer;
  String? account;
  Set<String>? seen;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PushService.instance?.onForegroundMessage = refresh;
    timer = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
  }

  void refresh() {
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
        !ref.read(demoModeProvider) &&
        db.auth.currentUser != null) {
      ref.invalidate(customerNotificationsProvider);
      ref.invalidate(ordersProvider);
      ref.invalidate(orderHistoryProvider);
      ref.invalidate(customerOrderProvider);
      PushService.instance?.sync();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    timer?.cancel();
    PushService.instance?.onForegroundMessage = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(demoModeProvider)) {
      final id = ref.watch(sessionProvider).asData?.value.session?.user.id;
      if (id != account) {
        account = id;
        seen = null;
        notificationMessenger.currentState?.clearSnackBars();
      }
      if (id != null) {
        ref.listen(customerNotificationsProvider, (previous, next) {
          final rows = next.asData?.value;
          if (rows == null) return;
          final old = seen;
          seen = rows.map((r) => r['id'] as String).toSet();
          if (old == null) return;
          final fresh = rows
              .where((r) => !old.contains(r['id']) && r['read_at'] == null)
              .toList();
          if (fresh.isNotEmpty) {
            ref.invalidate(ordersProvider);
            ref.invalidate(orderHistoryProvider);
            notificationMessenger.currentState?.showSnackBar(
              SnackBar(
                content: Text(
                  notificationText(fresh.first, ref.read(localeProvider)),
                ),
                action: SnackBarAction(
                  label: tr(ref.read(localeProvider), 'viewUpdates'),
                  onPressed: () => widget.openNotification(fresh.first),
                ),
              ),
            );
          }
        });
      }
    }
    return widget.child;
  }
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(localeProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(l, 'orderUpdates')),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await db.rpc<void>('read_customer_notification');
                ref.invalidate(customerNotificationsProvider);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(tr(l, 'networkHelp'))));
                }
              }
            },
            child: Text(tr(l, 'markAllRead')),
          ),
        ],
      ),
      body: ref
          .watch(customerNotificationsProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, s) => Center(
              child: LoadFailure(
                language: l,
                retry: () => ref.invalidate(customerNotificationsProvider),
              ),
            ),
            data: (rows) => rows.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.notifications_none,
                            size: 40,
                            color: Brand.muted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            tr(l, 'noOrderUpdates'),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(customerNotificationsProvider);
                      await ref.read(customerNotificationsProvider.future);
                    },
                    child: ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: rows.length,
                      itemBuilder: (context, i) {
                        final row = rows[i];
                        return Card(
                          child: ListTile(
                            leading: Icon(
                              row['read_at'] == null
                                  ? Icons.notifications_active_outlined
                                  : Icons.notifications_none,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            title: Text(
                              notificationText(row, l),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: row['read_at'] == null
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                              ),
                            ),
                            subtitle: Text(
                              tr(l, 'openOrderUpdates'),
                              style: const TextStyle(fontSize: 11),
                            ),
                            onTap: () => openBuyerNotification(
                              row,
                              navigate: (route) {
                                if (context.mounted) context.push(route);
                              },
                              refresh: () {
                                ref.invalidate(customerNotificationsProvider);
                                ref.invalidate(customerOrderProvider);
                              },
                              onError: () {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(tr(l, 'networkHelp')),
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
    );
  }
}

String buyerNotificationRoute(Json row) =>
    row['conversation_id'] is String &&
        (row['conversation_id'] as String).isNotEmpty
    ? '/chat/${Uri.encodeComponent(row['conversation_id'] as String)}'
    : row['order_id'] is String && (row['order_id'] as String).isNotEmpty
    ? '/order/${Uri.encodeComponent(row['order_id'] as String)}'
    : '/notifications';
Future<void> openBuyerNotification(
  Json row, {
  required void Function(String) navigate,
  required void Function() refresh,
  required void Function() onError,
  Future<void> Function(String)? markRead,
}) async {
  navigate(buyerNotificationRoute(row));
  if (row['id'] is! String && row['notification_id'] is! String) return;
  try {
    if (markRead != null) {
      await markRead((row['id'] ?? row['notification_id']) as String);
    } else {
      await db
          .rpc<void>(
            'read_customer_notification',
            params: {'p_id': row['id'] ?? row['notification_id']},
          )
          .timeout(const Duration(seconds: 15));
    }
    refresh();
  } catch (_) {
    onError();
  }
}

/// Matches the seller header's Material badge, anchored to the 24px bell
/// rather than the surrounding 48px touch target.
class BuyerNotificationBell extends StatelessWidget {
  final int unread;
  const BuyerNotificationBell({super.key, required this.unread});
  @override
  Widget build(BuildContext context) => Badge(
    isLabelVisible: unread > 0,
    backgroundColor: const Color(0xffe00020),
    textColor: Colors.white,
    label: Text(unread > 99 ? '99+' : '$unread'),
    child: Icon(
      Icons.notifications_outlined,
      color: AppPalette.of(context).onBar,
      size: 24,
    ),
  );
}
