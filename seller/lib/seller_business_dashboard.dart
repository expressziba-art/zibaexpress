import 'seller_pickup_reminders.dart';

import 'package:flutter/material.dart';

import 'seller_auth.dart';
import 'seller_language.dart';
import 'seller_wallet.dart';
import 'seller_attention.dart';

class SellerBusinessDashboard extends StatefulWidget {
  const SellerBusinessDashboard({
    super.key,
    required this.storeName,
    this.store,
    required this.onProducts,
    required this.onOrders,
    required this.onAddProduct,
    this.loadDashboard,
  });
  final String storeName;
  final Json? store;
  final VoidCallback onProducts;
  final VoidCallback onOrders;
  final VoidCallback onAddProduct;
  final Future<Map<String, dynamic>> Function()? loadDashboard;
  @override
  State<SellerBusinessDashboard> createState() =>
      _SellerBusinessDashboardState();
}

class _SellerBusinessDashboardState extends State<SellerBusinessDashboard> {
  late Future<Map<String, dynamic>> data = load();
  Future<Map<String, dynamic>> load() async => widget.loadDashboard != null
      ? await widget.loadDashboard!()
      : Map<String, dynamic>.from(
          await db
              .rpc('seller_business_dashboard')
              .timeout(const Duration(seconds: 25)),
        );

  Future<void> refresh() async {
    if (!mounted) return;
    final next = load();
    setState(() {
      data = next;
    });
    try {
      await next;
    } catch (_) {
      /* FutureBuilder displays the retry state. */
    }
  }

  String t(String en, String ar, String ku) =>
      switch (SellerLanguage.of(context).code) {
        'ar' => ar,
        'ckb' => ku,
        _ => en,
      };
  String money(dynamic value) =>
      '${(value as num? ?? 0).round().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} IQD';
  String name(dynamic value) => value is Map
      ? (value[SellerLanguage.of(context).code] ?? value['en'] ?? '').toString()
      : value.toString();
  Future<void> orders(List rows) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _PickupOrders(
          rows: rows,
          title: t(
            'Process orders',
            'تجهيز الطلبات',
            'ئامادەکردنی داواکارییەکان',
          ),
          language: SellerLanguage.of(context).code,
        ),
      ),
    );
    if (mounted) await refresh();
  }

  Widget metric(String label, String value, {String? note}) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          if (note != null) Text(note, style: const TextStyle(fontSize: 11)),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final palette = sellerPalettes[SellerLanguage.of(context).appearance];
    return FutureBuilder<Map<String, dynamic>>(
      future: data,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SellerBalanceCard(),
                Text(
                  t(
                    'Could not load dashboard',
                    'تعذر تحميل لوحة التحكم',
                    'نەتوانرا داشبۆرد بار بکرێت',
                  ),
                ),
                TextButton(
                  onPressed: () => refresh(),
                  child: Text(t('Retry', 'إعادة المحاولة', 'دووبارە')),
                ),
              ],
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final d = snapshot.data!,
            months = d['monthly'] as List,
            best = d['best'] as List;
        final maxAmount = months.fold<double>(
          1,
          (v, m) => (m['amount'] as num).toDouble() > v
              ? (m['amount'] as num).toDouble()
              : v,
        );
        return RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              SellerAttention(onOrders: widget.onOrders, metrics: d),
              if (widget.store != null)
                SellerPickupReminders(store: widget.store!),
              const SellerBalanceCard(),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: LinearGradient(
                    colors: [palette.$2, Theme.of(context).colorScheme.primary],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.storeName,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      t("Today's revenue", "إيرادات اليوم", "داهاتی ئەمڕۆ"),
                      style: const TextStyle(color: Colors.white),
                    ),
                    Text(
                      money(d['today_revenue']),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      t(
                        'Delivered sales · after discounts · Iraq time',
                        'مبيعات مسلّمة · بعد الخصومات · توقيت العراق',
                        'فرۆشتنی گەیەندراو · دوای داشکاندن · کاتی عێراق',
                      ),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, box) => Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final entry in [
                      (
                        t(
                          'Total orders',
                          'إجمالي الطلبات',
                          'کۆی داواکارییەکان',
                        ),
                        '${d['total_orders']}',
                        null,
                      ),
                      (
                        t(
                          'Pending orders',
                          'طلبات قيد التجهيز',
                          'داواکاریی چاوەڕوان',
                        ),
                        '${d['pending_orders']}',
                        null,
                      ),
                      (
                        t('Store visits', 'زيارات المتجر', 'سەردانی فرۆشگا'),
                        '—',
                        t(
                          'Tracking not configured',
                          'التتبع غير مفعّل',
                          'شوێنکەوتن ڕێکنەخراوە',
                        ),
                      ),
                    ])
                      SizedBox(
                        width: (box.maxWidth - 10) / 2,
                        child: metric(entry.$1, entry.$2, note: entry.$3),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                t('Quick actions', 'إجراءات سريعة', 'کردارە خێراکان'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton(
                    onPressed: widget.onAddProduct,
                    child: Text(
                      t('Add product', 'إضافة منتج', 'زیادکردنی کاڵا'),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: widget.onOrders,
                    child: Text(
                      t(
                        'Process orders',
                        'تجهيز الطلبات',
                        'ئامادەکردنی داواکاری',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t(
                          'Monthly sales',
                          'المبيعات الشهرية',
                          'فرۆشتنی مانگانە',
                        ),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        t(
                          'Delivered revenue · last 6 months',
                          'إيرادات التسليم · آخر 6 أشهر',
                          'داهاتی گەیاندن · دوایین ٦ مانگ',
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 16),
                      for (final m in months)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('${m['month']}'),
                                  Text(
                                    money(m['amount']),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              LinearProgressIndicator(
                                value:
                                    (m['amount'] as num).toDouble() / maxAmount,
                                minHeight: 10,
                                borderRadius: BorderRadius.circular(8),
                                backgroundColor: palette.$3,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  'Best-selling products',
                  'المنتجات الأكثر مبيعاً',
                  'زۆرترین فرۆشراوەکان',
                ),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (best.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    t(
                      'Your first delivered sale will appear here',
                      'ستظهر أول عملية بيع مسلّمة هنا',
                      'یەکەم فرۆشتنی گەیەندراو لێرە دەردەکەوێت',
                    ),
                  ),
                ),
              for (final p in best)
                Card(
                  child: ListTile(
                    title: Text(name(p['name'])),
                    subtitle: Text(
                      t(
                        '${p['quantity']} sold',
                        '${p['quantity']} مباع',
                        '${p['quantity']} فرۆشراو',
                      ),
                    ),
                    trailing: Text(money(p['amount'])),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _PickupOrders extends StatefulWidget {
  const _PickupOrders({
    required this.rows,
    required this.title,
    required this.language,
  });
  final List rows;
  final String title, language;
  @override
  State<_PickupOrders> createState() => _PickupOrdersState();
}

class _PickupOrdersState extends State<_PickupOrders> {
  String? busy, error;
  String t(String en, String ar, String ku) => widget.language == 'ar'
      ? ar
      : widget.language == 'ckb'
      ? ku
      : en;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          t(
            'Prepare your items after admin confirmation, then mark them ready for pickup. ZibaExpress manages shipment.',
            'جهّز منتجاتك بعد تأكيد الإدارة ثم حدد أنها جاهزة للاستلام. تدير ZibaExpress الشحن.',
            'دوای پشتڕاستکردنەوەی بەڕێوەبەر کاڵاکانت ئامادە بکە و دیاری بکە ئامادەی وەرگرتنن. زێبا ئێکسپرێس گەیاندن بەڕێوە دەبات.',
          ),
        ),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.red)),
        if (widget.rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              t(
                'No pending orders',
                'لا توجد طلبات معلقة',
                'داواکاریی چاوەڕوان نییە',
              ),
            ),
          ),
        for (final row in widget.rows)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '#ZE-${row['number']}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final item in row['items'])
                    Text(
                      '${item['name'][widget.language] ?? item['name']['en']} × ${item['quantity']}',
                    ),
                  if (row['status'] == 'placed')
                    Text(
                      t(
                        'Awaiting admin confirmation',
                        'بانتظار تأكيد الإدارة',
                        'چاوەڕوانی پشتڕاستکردنەوەی بەڕێوەبەر',
                      ),
                    )
                  else if (row['ready'] == true)
                    Text(
                      t(
                        'Ready for admin pickup',
                        'جاهز لاستلام الإدارة',
                        'ئامادەی وەرگرتنی بەڕێوەبەر',
                      ),
                      style: const TextStyle(color: Colors.green),
                    )
                  else
                    FilledButton(
                      onPressed: busy != null
                          ? null
                          : () async {
                              setState(() {
                                busy = row['id'];
                                error = null;
                              });
                              try {
                                await db.rpc(
                                  'seller_mark_ready',
                                  params: {'p_order': row['id']},
                                );
                                if (mounted) {
                                  setState(() => row['ready'] = true);
                                }
                              } catch (_) {
                                if (mounted) {
                                  setState(
                                    () => error = t(
                                      'Could not update. Refresh and try again.',
                                      'تعذر التحديث. حدّث وحاول مجدداً.',
                                      'نەتوانرا نوێ بکرێتەوە. دووبارە هەوڵ بدەوە.',
                                    ),
                                  );
                                }
                              } finally {
                                if (mounted) setState(() => busy = null);
                              }
                            },
                      child: Text(
                        t(
                          'Ready for pickup',
                          'جاهز للاستلام',
                          'ئامادەی وەرگرتن',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class SellerBalanceCard extends StatefulWidget {
  const SellerBalanceCard({super.key, this.load});
  final Future<dynamic> Function()? load;
  @override
  State<SellerBalanceCard> createState() => _SellerBalanceCardState();
}

class _SellerBalanceCardState extends State<SellerBalanceCard> {
  late Future<dynamic> balance = load();
  Future<dynamic> load() => (widget.load?.call() ?? db.rpc('seller_wallet'))
      .timeout(const Duration(seconds: 25));
  @override
  Widget build(BuildContext context) => Card(
    child: FutureBuilder<dynamic>(
      future: balance,
      builder: (context, snapshot) => ListTile(
        leading: const Icon(Icons.account_balance_wallet_outlined),
        title: const SellerText('Earnings & wallet'),
        subtitle: snapshot.hasError
            ? const SellerText('Balance unavailable. Tap retry.')
            : snapshot.hasData
            ? Text('${snapshot.data['available']} IQD')
            : const LinearProgressIndicator(),
        trailing: snapshot.hasError
            ? IconButton(
                tooltip: 'Retry',
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(() {
                  balance = load();
                }),
              )
            : const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const SellerWallet())),
      ),
    ),
  );
}
