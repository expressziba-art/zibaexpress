import 'package:flutter/material.dart';

import 'seller_auth.dart';
import 'seller_language.dart';
import 'seller_products.dart';
import 'seller_inventory.dart';
import 'seller_questions.dart';

class SellerAttention extends StatefulWidget {
  const SellerAttention({
    super.key,
    required this.onOrders,
    required this.metrics,
    this.loadQuestions,
  });
  final VoidCallback onOrders;
  final Json metrics;
  final Future<int> Function()? loadQuestions;
  @override
  State<SellerAttention> createState() => _SellerAttentionState();
}

class _SellerAttentionState extends State<SellerAttention> {
  late Future<int> questions = load();
  Future<int> load() =>
      (widget.loadQuestions?.call() ??
              db
                  .from('buyer_questions')
                  .count()
                  .eq('seller_id', db.auth.currentUser!.id)
                  .isFilter('answered_at', null))
          .timeout(const Duration(seconds: 20));
  @override
  void didUpdateWidget(covariant SellerAttention oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.metrics != widget.metrics) questions = load();
  }

  String t(String en, String ar, String ku) =>
      switch (SellerLanguage.of(context).code) {
        'ar' => ar,
        'ckb' => ku,
        _ => en,
      };
  void page(String title, Widget child) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: child,
      ),
    ),
  );
  Widget action(
    IconData icon,
    String title,
    String detail,
    int count,
    VoidCallback tap,
  ) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(detail),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$count',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const Icon(Icons.chevron_right),
      ],
    ),
    onTap: tap,
  );
  @override
  Widget build(BuildContext context) {
    final pending = (widget.metrics['pending_orders'] as num? ?? 0).toInt();
    final rejected = (widget.metrics['rejected'] as num? ?? 0).toInt();
    final low = (widget.metrics['low_stock'] as num? ?? 0).toInt();
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              t('Needs your attention', 'يحتاج اهتمامك', 'پێویستی بە سەرنجتە'),
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (pending > 0)
            action(
              Icons.local_shipping_outlined,
              t('Orders to process', 'طلبات للتجهيز', 'داواکاری بۆ ئامادەکردن'),
              t(
                'Review orders and pickup details',
                'راجع الطلبات وتفاصيل الاستلام',
                'داواکاری و وردەکاری وەرگرتن ببینە',
              ),
              pending,
              widget.onOrders,
            ),
          if (rejected > 0)
            action(
              Icons.edit_note,
              t(
                'Products need changes',
                'منتجات تحتاج تعديلات',
                'کاڵاکان پێویستیان بە گۆڕانکارییە',
              ),
              t(
                'Review feedback and resubmit',
                'راجع الملاحظات وأعد الإرسال',
                'تێبینییەکان ببینە و دووبارە بینێرە',
              ),
              rejected,
              () => page(
                t('Products', 'المنتجات', 'کاڵاکان'),
                const SellerProducts(initialFilter: 'rejected'),
              ),
            ),
          if (low > 0)
            action(
              Icons.inventory_2_outlined,
              t('Low stock', 'مخزون منخفض', 'کەمی کۆگا'),
              t(
                '5 or fewer available · Review inventory',
                '5 أو أقل متاحة · راجع المخزون',
                '٥ یان کەمتر بەردەستە · کۆگا ببینە',
              ),
              low,
              () => page(
                t('Inventory', 'المخزون', 'کۆگا'),
                const SellerInventory(lowStockOnly: true),
              ),
            ),
          FutureBuilder<int>(
            future: questions,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return ListTile(
                  title: Text(
                    t(
                      'Messages could not load',
                      'تعذر تحميل الرسائل',
                      'نەتوانرا نامەکان بار بکرێن',
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: t('Retry', 'إعادة المحاولة', 'دووبارە'),
                    icon: const Icon(Icons.refresh),
                    onPressed: () => setState(() {
                      questions = load();
                    }),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: LinearProgressIndicator(),
                );
              }
              if (snapshot.data! > 0) {
                return action(
                  Icons.mail_outline,
                  t(
                    'Unanswered questions',
                    'أسئلة دون إجابة',
                    'پرسیاری بێ وەڵام',
                  ),
                  t(
                    'Help buyers decide',
                    'ساعد المشترين على الاختيار',
                    'یارمەتی کڕیاران بدە',
                  ),
                  snapshot.data!,
                  () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SellerQuestions(),
                      ),
                    );
                    if (mounted) {
                      setState(() {
                        questions = load();
                      });
                    }
                  },
                );
              }
              if (pending + rejected + low == 0) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    t(
                      'You’re all caught up',
                      'لا توجد مهام معلقة',
                      'هیچ ئەرکێکی چاوەڕوان نییە',
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
    );
  }
}
