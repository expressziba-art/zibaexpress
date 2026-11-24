import 'dart:async';

import 'package:flutter/material.dart';

import 'seller_auth.dart';
import 'seller_language.dart';
import 'seller_orders.dart';

String pickupStage(Json row, DateTime now) {
  if (row['collected_at'] != null) return 'collected';
  final time = DateTime.tryParse('${row['scheduled_at']}');
  if (time == null) return 'waiting';
  return time.isBefore(now) ? 'overdue' : 'scheduled';
}

class SellerPickupReminders extends StatefulWidget {
  const SellerPickupReminders({super.key, required this.store});
  final Json store;
  @override
  State<SellerPickupReminders> createState() => _PickupRemindersState();
}

class _PickupRemindersState extends State<SellerPickupReminders>
    with WidgetsBindingObserver {
  late Future<List<Json>> future = load();
  Timer? timer;
  bool refreshing = false;
  String? opening;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(minutes: 1), (_) => refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<List<Json>> load() async {
    final rows = <Json>[];
    for (var offset = 0; ; offset += 50) {
      final result = await db
          .rpc(
            'seller_orders',
            params: {'p_filter': 'processing', 'p_offset': offset},
          )
          .timeout(const Duration(seconds: 20));
      final orders = List<Json>.from(result['orders']);
      if (orders.isEmpty) break;
      final pickups = await db
          .from('seller_pickups')
          .select('order_id,scheduled_at,collected_at,parcels')
          .eq('seller_id', db.auth.currentUser!.id)
          .inFilter('order_id', orders.map((r) => r['id']).toList())
          .isFilter('collected_at', null)
          .timeout(const Duration(seconds: 20));
      for (final pickup in pickups) {
        final order = orders.firstWhere((r) => r['id'] == pickup['order_id']);
        rows.add({...pickup, 'number': order['number']});
      }
      if (orders.length < 50) break;
    }
    rows.sort(
      (a, b) => ('${a['scheduled_at'] ?? '9999'}').compareTo(
        '${b['scheduled_at'] ?? '9999'}',
      ),
    );
    return rows;
  }

  Future<void> refresh() async {
    if (refreshing || !mounted) return;
    refreshing = true;
    final next = load();
    setState(() { future = next; });
    try {
      await next;
    } catch (_) {
    } finally {
      refreshing = false;
    }
  }

  String t(String en, String ar, String ku) =>
      switch (SellerLanguage.of(context).code) {
        'ar' => ar,
        'ckb' => ku,
        _ => en,
      };
  Future<void> open(Json row) async {
    if (opening != null) return;
    setState(() => opening = row['order_id']);
    try {
      final result = await db
          .rpc('seller_orders', params: {'p_order': row['order_id']})
          .timeout(const Duration(seconds: 20));
      final orders = result['orders'] as List;
      if (orders.isEmpty) throw StateError('Unavailable');
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SellerOrderDetails(
            order: Json.from(orders.first),
            store: widget.store,
          ),
        ),
      );
      if (mounted) await refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Could not open order. Try again.',
                'تعذر فتح الطلب. حاول مجدداً.',
                'نەتوانرا داواکاری بکرێتەوە. دووبارە هەوڵ بدەوە.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => opening = null);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t(
                    'Pickup reminders',
                    'تذكيرات الاستلام',
                    'بیرخستنەوەی وەرگرتن',
                  ),
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: t('Refresh', 'تحديث', 'نوێکردنەوە'),
                onPressed: refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          FutureBuilder<List<Json>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return TextButton(
                  onPressed: refresh,
                  child: Text(
                    t(
                      'Could not load pickups. Retry',
                      'تعذر تحميل الاستلامات. أعد المحاولة',
                      'وەرگرتنەکان بار نەکران. دووبارە',
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) return const LinearProgressIndicator();
              if (snapshot.data!.isEmpty) {
                return Text(
                  t(
                    'No pickups waiting for collection',
                    'لا توجد طرود بانتظار الاستلام',
                    'هیچ پاکەتێک چاوەڕوانی وەرگرتن نییە',
                  ),
                );
              }
              return Column(
                children: [
                  for (final row in snapshot.data!)
                    Builder(
                      builder: (context) {
                        final stage = pickupStage(row, DateTime.now());
                        final time = DateTime.tryParse('${row['scheduled_at']}')
                            ?.toUtc()
                            .add(const Duration(hours: 3));
                        final status = stage == 'overdue'
                            ? t(
                                'Pickup time passed · awaiting collection',
                                'مر موعد الاستلام · بانتظار السائق',
                                'کاتی وەرگرتن تێپەڕیوە · چاوەڕوانی شۆفێر',
                              )
                            : stage == 'waiting'
                            ? t(
                                'Awaiting admin scheduling',
                                'بانتظار تحديد الموعد من الإدارة',
                                'چاوەڕوانی دیاریکردنی کات',
                              )
                            : t(
                                'Scheduled pickup',
                                'استلام مجدول',
                                'وەرگرتنی دیاریکراو',
                              );
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            stage == 'overdue'
                                ? Icons.schedule
                                : Icons.local_shipping_outlined,
                            color: stage == 'overdue'
                                ? Theme.of(context).colorScheme.error
                                : Theme.of(context).colorScheme.primary,
                          ),
                          title: Text(
                            '#ZE-${row['number']} · ${row['parcels']} ${t('parcels', 'طرود', 'پاکەت')}',
                          ),
                          subtitle: Text(
                            '$status${time == null ? '' : '\n${time.toIso8601String().substring(0, 16).replaceAll('T', ' ')} · ${t('Iraq time', 'توقيت العراق', 'کاتی عێراق')}'}',
                          ),
                          trailing: opening == row['order_id']
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(),
                                )
                              : const Icon(Icons.chevron_right),
                          onTap: opening == null ? () => open(row) : null,
                        );
                      },
                    ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}
