import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'seller_auth.dart';
import 'seller_logistics.dart';
import 'seller_language.dart';
import 'order_print.dart' if (dart.library.html) 'order_print_web.dart';

String ot(BuildContext c, String en, String ar, String ku) =>
    switch (SellerLanguage.of(c).code) {
      'ar' => ar,
      'ckb' => ku,
      _ => en,
    };
String orderStatus(BuildContext c, String s) => switch (s) {
  'all' => ot(c, 'All', 'الكل', 'هەموو'),
  'new' => ot(c, 'New', 'جديد', 'نوێ'),
  'processing' => ot(c, 'Processing', 'قيد التجهيز', 'لە ئامادەکردن'),
  'placed' => ot(c, 'Placed', 'تم الطلب', 'داواکراو'),
  'confirmed' => ot(c, 'Confirmed', 'مؤكد', 'پشتڕاستکراو'),
  'preparing' => ot(c, 'Preparing', 'جارٍ التحضير', 'ئامادە دەکرێت'),
  'shipped' => ot(c, 'Shipped', 'تم الشحن', 'نێردراو'),
  'out_for_delivery' => ot(c, 'Out for delivery', 'قيد التوصيل', 'لە گەیاندن'),
  'delivered' => ot(c, 'Delivered', 'تم التسليم', 'گەیەندراو'),
  'returned' => ot(c, 'Returned', 'مرتجع', 'گەڕاوە'),
  'refunded' => ot(c, 'Refunded', 'تم رد المبلغ', 'پارە گەڕاوەتەوە'),
  'cancelled' => ot(c, 'Cancelled', 'ملغي', 'هەڵوەشاوە'),
  'failed_delivery' => ot(
    c,
    'Delivery failed',
    'تعذر التوصيل',
    'گەیاندن سەرنەکەوت',
  ),
  _ => s,
};
String orderMoney(num n) =>
    '${n.round().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} IQD';
String itemName(BuildContext c, dynamic n) =>
    n is Map ? '${n[SellerLanguage.of(c).code] ?? n['en'] ?? ''}' : '$n';

class SellerOrders extends StatefulWidget {
  const SellerOrders({super.key, required this.store});
  final Map<String, dynamic> store;
  @override
  State<SellerOrders> createState() => _SellerOrdersState();
}

class _SellerOrdersState extends State<SellerOrders> {
  List<Map<String, dynamic>> rows = [];
  String filter = 'all', search = '';
  int total = 0, generation = 0;
  bool loading = true;
  String? error;
  Timer? poll, debounce;
  RealtimeChannel? channel;
  @override
  void initState() {
    super.initState();
    refresh();
    final uid = db.auth.currentUser!.id;
    channel = db
        .channel('seller-orders-$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'seller_order_management',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'seller_id',
            value: uid,
          ),
          callback: (_) => refresh(silent: true),
        )
        .subscribe();
    poll = Timer.periodic(
      const Duration(seconds: 20),
      (_) => refresh(silent: true),
    );
  }

  @override
  void dispose() {
    poll?.cancel();
    debounce?.cancel();
    if (channel != null) db.removeChannel(channel!);
    super.dispose();
  }

  Future<void> refresh({bool more = false, bool silent = false}) async {
    final request = ++generation;
    final offset = more ? rows.length : 0;
    if (!silent) setState(() => loading = true);
    try {
      final result = await db.rpc(
        'seller_orders',
        params: {'p_filter': filter, 'p_search': search, 'p_offset': offset},
      );
      if (!mounted || request != generation) return;
      setState(() {
        final fetched = (result['orders'] as List)
            .map((r) => Map<String, dynamic>.from(r))
            .toList();
        rows = more ? [...rows, ...fetched] : fetched;
        total = (result['total'] as num).toInt();
        error = null;
      });
    } catch (_) {
      if (mounted && request == generation) {
        setState(
          () => error = ot(
            context,
            'Could not refresh orders. Pull down to retry.',
            'تعذر تحديث الطلبات. اسحب للأسفل للمحاولة.',
            'نەتوانرا داواکاری نوێ بکرێتەوە. بۆ خوارەوە ڕابکێشە.',
          ),
        );
      }
    } finally {
      if (mounted && request == generation) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () => refresh(),
    child: ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                ot(
                  context,
                  'Order management',
                  'إدارة الطلبات',
                  'بەڕێوەبردنی داواکاری',
                ),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              onPressed: () => refresh(),
              tooltip: ot(context, 'Refresh', 'تحديث', 'نوێکردنەوە'),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        Text(
          ot(
            context,
            'Live updates while open · Pull to refresh',
            'تحديثات مباشرة أثناء فتح التطبيق · اسحب للتحديث',
            'نوێکردنەوەی ڕاستەوخۆ کاتی کراوەبوون · ڕابکێشە بۆ نوێکردنەوە',
          ),
          style: const TextStyle(fontSize: 11),
        ),
        const SizedBox(height: 12),
        TextField(
          maxLength: 100,
          decoration: InputDecoration(
            hintText: ot(
              context,
              'Search order number or product',
              'ابحث برقم الطلب أو المنتج',
              'گەڕان بە ژمارەی داواکاری یان کاڵا',
            ),
            prefixIcon: const Icon(Icons.search),
            counterText: '',
          ),
          onChanged: (v) {
            debounce?.cancel();
            debounce = Timer(const Duration(milliseconds: 350), () {
              search = v.trim();
              refresh();
            });
          },
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in [
                'all',
                'new',
                'processing',
                'shipped',
                'delivered',
                'returned',
                'failed_delivery',
                'cancelled',
              ])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(orderStatus(context, f)),
                    selected: filter == f,
                    onSelected: (_) {
                      setState(() => filter = f);
                      refresh();
                    },
                  ),
                ),
            ],
          ),
        ),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.red)),
        if (loading) const LinearProgressIndicator(),
        if (!loading && rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              ot(
                context,
                'No orders in this view',
                'لا توجد طلبات في هذا العرض',
                'لەم بەشەدا داواکاری نییە',
              ),
            ),
          ),
        for (final row in rows)
          Card(
            child: ListTile(
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        SellerOrderDetails(order: row, store: widget.store),
                  ),
                );
                if (mounted) refresh();
              },
              title: Text(
                '#ZE-${row['number']}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(orderStatus(context, row['status'])),
                  Text(
                    '${(row['items'] as List).fold<int>(0, (n, i) => n + (i['quantity'] as num).toInt())} ${ot(context, 'items', 'قطعة', 'دانە')} · ${orderMoney((row['subtotal'] as num) - (row['discount'] as num))}',
                  ),
                  if (row['cancellation_decision'] == 'requested')
                    Text(
                      ot(
                        context,
                        'Cancellation requested',
                        'تم طلب الإلغاء',
                        'داوای هەڵوەشاندنەوە کراوە',
                      ),
                      style: const TextStyle(color: Colors.red),
                    ),
                  if (row['ready_at'] != null &&
                      [
                        'placed',
                        'confirmed',
                        'preparing',
                      ].contains(row['status']))
                    Text(
                      ot(
                        context,
                        'Ready for pickup',
                        'جاهز للاستلام',
                        'ئامادەی وەرگرتن',
                      ),
                    ),
                ],
              ),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
        if (rows.length < total)
          TextButton(
            onPressed: loading ? null : () => refresh(more: true),
            child: Text(
              ot(context, 'Load more', 'تحميل المزيد', 'زیاتر باربکە'),
            ),
          ),
      ],
    ),
  );
}

class SellerOrderDetails extends StatefulWidget {
  const SellerOrderDetails({
    super.key,
    required this.order,
    required this.store,
  });
  final Map<String, dynamic> order, store;
  @override
  State<SellerOrderDetails> createState() => _SellerOrderDetailsState();
}

class _SellerOrderDetailsState extends State<SellerOrderDetails> {
  late Map<String, dynamic> row = widget.order;
  bool busy = false;
  String? error;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 10), (_) => reload());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  String t(String en, String ar, String ku) => ot(context, en, ar, ku);
  Future<void> reload() async {
    try {
      final d = await db.rpc('seller_orders', params: {'p_order': row['id']});
      if (mounted && (d['orders'] as List).isNotEmpty) {
        setState(() => row = Map<String, dynamic>.from(d['orders'][0]));
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'Could not refresh order',
            'تعذر تحديث الطلب',
            'نەتوانرا داواکاری نوێ بکرێتەوە',
          ),
        );
      }
    }
  }

  Future<void> act(String action) async {
    String reason = '';
    if (action == 'request_cancel') {
      final controller = TextEditingController();
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(
            t('Request cancellation', 'طلب إلغاء', 'داوای هەڵوەشاندنەوە'),
          ),
          content: TextField(
            controller: controller,
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: t(
                'Reason for admin',
                'السبب للإدارة',
                'هۆکار بۆ بەڕێوەبەر',
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t('Back', 'رجوع', 'گەڕانەوە')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(t('Send request', 'إرسال الطلب', 'ناردنی داواکاری')),
            ),
          ],
        ),
      );
      reason = controller.text.trim();
      controller.dispose();
      if (yes != true) return;
      if (reason.length < 3) {
        setState(
          () => error = t(
            'Enter a reason of at least 3 characters',
            'أدخل سبباً من 3 أحرف على الأقل',
            'هۆکارێکی لانیکەم ٣ پیت بنووسە',
          ),
        );
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await db.rpc(
        'seller_order_action',
        params: {'p_order': row['id'], 'p_action': action, 'p_reason': reason},
      );
      await reload();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is PostgrestException
              ? e.message
              : t(
                  'Could not update. Try again.',
                  'تعذر التحديث. حاول مجدداً.',
                  'نەتوانرا نوێ بکرێتەوە. دووبارە بکەوە.',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> printDoc(bool packing) async {
    final esc = const HtmlEscape().convert;
    final title = t(
      packing ? 'Packing slip' : 'Invoice',
      packing ? 'قائمة التعبئة' : 'فاتورة',
      packing ? 'لیستی پاکەت' : 'پسووڵە',
    );
    final language = SellerLanguage.of(context).code;
    final items = row['items'] as List;
    final html =
        '''<!doctype html><html lang="$language" dir="${language == 'en' ? 'ltr' : 'rtl'}"><head><meta charset="utf-8"><title>${esc(title)} ZE-${row['number']}</title><style>body{font:15px Arial,sans-serif;padding:28px;color:#222}h1{font-size:24px}table{width:100%;border-collapse:collapse;margin:24px 0}th,td{padding:10px;border-bottom:1px solid #ddd;text-align:start}small{color:#666}@media print{body{padding:0}}</style></head><body><h1>ZibaExpress · ${esc(title)}</h1><h2>${esc('${widget.store['store_name']}')}</h2><p>#ZE-${row['number']} · ${esc('${row['created_at']}')}</p><p>${esc(orderStatus(context, row['status']))} · ${esc('${row['payment_method']}')}</p><table><thead><tr><th>${esc(t('Product', 'المنتج', 'کاڵا'))}</th><th>${esc(t('Quantity', 'الكمية', 'ژمارە'))}</th>${packing ? '' : '<th>${esc(t('Unit price', 'سعر الوحدة', 'نرخی دانە'))}</th><th>${esc(t('Total', 'الإجمالي', 'کۆ'))}</th>'}</tr></thead><tbody>${items.map((i) => '<tr><td>${esc(itemName(context, i['name']))}<br><small>${esc((i['attributes'] as Map).entries.map((e) => '${e.key}: ${e.value}').join(' · '))}<br>${esc('${i['sku']}')}</small></td><td>${i['quantity']}</td>${packing ? '' : '<td>${esc(orderMoney(i['unit_price']))}</td><td>${esc(orderMoney((i['unit_price'] as num) * (i['quantity'] as num)))}</td>'}</tr>').join()}</tbody></table>${packing ? '<p>☐ ${esc(t('Items checked and packed', 'تم فحص وتعبئة المنتجات', 'کاڵاکان پشکنراون و پاکەتکراون'))}</p>' : '<p>${esc(t('Subtotal', 'المجموع الفرعي', 'کۆی بەشی'))}: ${esc(orderMoney(row['subtotal']))}</p><p>${esc(t('Allocated discount', 'الخصم المخصص', 'داشکاندنی دیاریکراو'))}: −${esc(orderMoney(row['discount']))}</p><h3>${esc(t('Seller items total', 'إجمالي منتجات البائع', 'کۆی کاڵای فرۆشیار'))}: ${esc(orderMoney((row['subtotal'] as num) - (row['discount'] as num)))}</h3>'}<p>${esc(t('Seller items only. Delivery charges are managed by ZibaExpress. This document is not proof of payment.', 'منتجات هذا البائع فقط. تدير ZibaExpress رسوم التوصيل. هذا المستند ليس إثبات دفع.', 'تەنها کاڵای ئەم فرۆشیارە. زێبا ئێکسپرێس کرێی گەیاندن بەڕێوە دەبات. ئەم بەڵگەیە بەڵگەی پارەدان نییە.'))}</p></body></html>''';
    try {
      await printSellerDocument(html, 'ZibaExpress-${row['number']}');
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'Could not open printing. Try again on Android or a web browser.',
            'تعذر فتح الطباعة. حاول على أندرويد أو المتصفح.',
            'نەتوانرا چاپ بکرێتەوە. لە ئەندرۆید یان وێب دووبارە بکەوە.',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = ['placed', 'confirmed', 'preparing'].contains(row['status']);
    final cancelling = row['cancellation_decision'] == 'requested';
    final delivery = row['delivery_details'] as Map? ?? {};
    return Scaffold(
      appBar: AppBar(title: Text('#ZE-${row['number']}')),
      body: RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              orderStatus(context, row['status']),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text('${row['created_at']}'.substring(0, 10)),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t(
                        'Preparation progress',
                        'مراحل التجهيز',
                        'قۆناغەکانی ئامادەکردن',
                      ),
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    for (final step in [
                      (
                        t('Accepted', 'تم القبول', 'پەسەندکرا'),
                        row['accepted_at'],
                      ),
                      (
                        t('Preparing', 'جارٍ التحضير', 'ئامادە دەکرێت'),
                        row['preparing_at'],
                      ),
                      (
                        t(
                          'Ready for pickup',
                          'جاهز للاستلام',
                          'ئامادەی وەرگرتن',
                        ),
                        row['ready_at'],
                      ),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Icon(
                              step.$2 != null
                                  ? Icons.check_circle
                                  : Icons.radio_button_unchecked,
                              color: step.$2 != null
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context).colorScheme.outline,
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text(step.$1)),
                          ],
                        ),
                      ),
                    const Divider(),
                    Text(
                      '${t('Payment method', 'طريقة الدفع', 'شێوازی پارەدان')}: ${row['payment_method'] == 'cod' ? t('Cash on delivery', 'الدفع عند الاستلام', 'پارەدان لە کاتی وەرگرتن') : row['payment_method'] ?? '—'}',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            for (final i in row['items'])
              Card(
                child: ListTile(
                  title: Text(itemName(context, i['name'])),
                  subtitle: Text(
                    '${(i['attributes'] as Map).values.join(' / ')} · ×${i['quantity']}',
                  ),
                  trailing: Text(
                    orderMoney(
                      (i['unit_price'] as num) * (i['quantity'] as num),
                    ),
                  ),
                ),
              ),
            Text(
              '${t('Seller items total', 'إجمالي منتجات البائع', 'کۆی کاڵای فرۆشیار')}: ${orderMoney((row['subtotal'] as num) - (row['discount'] as num))}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () => printDoc(false),
                  child: Text(
                    t('Print invoice', 'طباعة فاتورة', 'چاپی پسووڵە'),
                  ),
                ),
                OutlinedButton(
                  onPressed: () => printDoc(true),
                  child: Text(
                    t('Packing slip', 'قائمة التعبئة', 'لیستی پاکەت'),
                  ),
                ),
              ],
            ),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.red)),
            if (active) ...[
              const SizedBox(height: 18),
              if (cancelling) ...[
                Text(
                  t(
                    'Cancellation awaiting admin review',
                    'الإلغاء بانتظار مراجعة الإدارة',
                    'هەڵوەشاندنەوە چاوەڕوانی پێداچوونەوەیە',
                  ),
                  style: const TextStyle(color: Colors.red),
                ),
                TextButton(
                  onPressed: busy ? null : () => act('withdraw_cancel'),
                  child: Text(
                    t('Withdraw request', 'سحب الطلب', 'ڕاکێشانەوەی داواکاری'),
                  ),
                ),
              ] else ...[
                if (row['accepted_at'] == null)
                  FilledButton(
                    onPressed: busy ? null : () => act('accept'),
                    child: Text(
                      t('Accept order', 'قبول الطلب', 'قبوڵکردنی داواکاری'),
                    ),
                  )
                else if (row['preparing_at'] == null)
                  FilledButton(
                    onPressed: busy ? null : () => act('prepare'),
                    child: Text(
                      t(
                        'Start preparing',
                        'بدء التحضير',
                        'دەستپێکردنی ئامادەکردن',
                      ),
                    ),
                  )
                else if (row['ready_at'] == null)
                  FilledButton(
                    onPressed: busy ? null : () => act('ready'),
                    child: Text(
                      t('Ready for pickup', 'جاهز للاستلام', 'ئامادەی وەرگرتن'),
                    ),
                  )
                else
                  Text(
                    t(
                      'Ready · Waiting for ZibaExpress pickup',
                      'جاهز · بانتظار استلام ZibaExpress',
                      'ئامادە · چاوەڕوانی وەرگرتنی زێبا ئێکسپرێس',
                    ),
                  ),
                TextButton(
                  onPressed: busy ? null : () => act('request_cancel'),
                  child: Text(
                    t(
                      'Request cancellation',
                      'طلب الإلغاء',
                      'داوای هەڵوەشاندنەوە',
                    ),
                  ),
                ),
              ],
            ],
            if ('${row['cancellation_reason'] ?? ''}'.isNotEmpty)
              Text(
                '${t('Cancellation reason', 'سبب الإلغاء', 'هۆکاری هەڵوەشاندنەوە')}: ${row['cancellation_reason']}',
                style: const TextStyle(color: Colors.red),
              ),
            if ('${row['admin_note'] ?? ''}'.isNotEmpty)
              Text(
                '${t('Admin note', 'ملاحظة الإدارة', 'تێبینی بەڕێوەبەر')}: ${row['admin_note']}',
                style: const TextStyle(color: Colors.red),
              ),
            SellerLogistics(order: row, store: widget.store, onChanged: reload),
            if (delivery['courier'] != null)
              Text(
                '${t('Courier', 'شركة التوصيل', 'کۆمپانیای گەیاندن')}: ${delivery['courier']}',
              ),
            if (delivery['tracking_number'] != null)
              SelectableText(
                '${t('Tracking number', 'رقم التتبع', 'ژمارەی شوێنکەوتن')}: ${delivery['tracking_number']}',
              ),
            const SizedBox(height: 18),
            Text(
              t('Delivery history', 'سجل التوصيل', 'مێژووی گەیاندن'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            for (final h in row['history'] ?? [])
              ListTile(
                title: Text(orderStatus(context, h['status'])),
                subtitle: Text('${h['created_at']}'),
              ),
          ],
        ),
      ),
    );
  }
}
