import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'seller_auth.dart';
import 'seller_language.dart';
import 'wallet_download.dart' if (dart.library.html) 'wallet_download_web.dart';

class SellerWallet extends StatefulWidget {
  const SellerWallet({super.key});
  @override
  State<SellerWallet> createState() => _SellerWalletState();
}

class _SellerWalletState extends State<SellerWallet> {
  Map<String, dynamic>? data;
  String? error;
  bool busy = false;
  int period = 0;
  Timer? timer;
  String t(String en, String ar, String ku) =>
      switch (SellerLanguage.of(context).code) {
        'ar' => ar,
        'ckb' => ku,
        _ => en,
      };
  String money(dynamic n) =>
      '${(n as num? ?? 0).round().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} IQD';
  String date(dynamic value) => value == null
      ? '—'
      : DateTime.parse(value.toString()).toLocal().toString().substring(0, 16);
  List<Map<String, dynamic>> rows(String key) => (data?[key] as List? ?? [])
      .map((r) => Map<String, dynamic>.from(r))
      .toList();
  num sum(List<Map<String, dynamic>> list, String key) =>
      list.fold<num>(0, (v, r) => v + (r[key] as num? ?? 0));
  bool inPeriod(Map<String, dynamic> r) =>
      period == 0 ||
      DateTime.parse(r['created_at'])
          .isAfter(DateTime.now().subtract(Duration(days: period)));
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 20), (_) => load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  bool fetching = false;
  Future<void> load() async {
    if (fetching) return;
    fetching = true;
    try {
      final result = Map<String, dynamic>.from(
        await db.rpc('seller_wallet').timeout(const Duration(seconds: 20)),
      );
      if (mounted) {
        setState(() {
          data = result;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'Could not refresh wallet. Check your connection and retry.',
            'تعذر تحديث المحفظة. تحقق من الاتصال وأعد المحاولة.',
            'نەتوانرا جزدان نوێ بکرێتەوە. پەیوەندییەکەت بپشکنە و دووبارە بکەوە.',
          ),
        );
      }
    } finally {
      fetching = false;
    }
  }

  String status(String s) => switch (s) {
    'requested' => t('Requested', 'قيد الطلب', 'داواکراو'),
    'paid' => t('Paid', 'مدفوع', 'دراو'),
    'rejected' => t('Rejected', 'مرفوض', 'ڕەتکراوە'),
    'cancelled' => t('Cancelled', 'ملغى', 'هەڵوەشاوە'),
    'settlement' => t('Settlement', 'تسوية', 'یەکلاییکردنەوە'),
    _ => t(
      'Return reversal',
      'عكس تسوية المرتجع',
      'گەڕاندنەوەی یەکلاییکردنەوە',
    ),
  };
  Future<void> withdraw() async {
    final amount = TextEditingController(),
        destination = TextEditingController();
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
    final key =
        '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
    bool sending = false;
    String? failure;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(
            t('Request withdrawal', 'طلب سحب', 'داوای ڕاکێشانی پارە'),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t(
                    'Admin processes payouts manually. This request does not transfer money. Never enter a password, PIN or card security code.',
                    'يعالج المسؤول الدفعات يدوياً. الطلب لا يحول المال. لا تدخل كلمة مرور أو رمز أمان.',
                    'بەڕێوەبەر پارەدان بە دەستی ئەنجام دەدات. ئەم داوایە پارە نانێرێت. وشەی نهێنی یان کۆدی ئاسایش مەنووسە.',
                  ),
                ),
                TextField(
                  controller: amount,
                  enabled: !sending,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: t('Amount (IQD)', 'المبلغ (د.ع)', 'بڕ (دینار)'),
                  ),
                ),
                TextField(
                  controller: destination,
                  enabled: !sending,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: t(
                      'Payout instructions / account reference',
                      'تعليمات الدفع / مرجع الحساب',
                      'ڕێنمایی پارەدان / ژمارەی هەژمار',
                    ),
                  ),
                ),
                if (failure != null)
                  Text(failure!, style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.pop(ctx),
              child: Text(t('Cancel', 'إلغاء', 'هەڵوەشاندنەوە')),
            ),
            FilledButton(
              onPressed: sending
                  ? null
                  : () async {
                      final value = int.tryParse(amount.text);
                      if (value == null ||
                          value <= 0 ||
                          value > (data?['available'] as num? ?? 0) ||
                          destination.text.trim().length < 5) {
                        update(
                          () => failure = t(
                            'Enter an available amount and payout instructions.',
                            'أدخل مبلغاً متاحاً وتعليمات الدفع.',
                            'بڕێکی بەردەست و ڕێنمایی پارەدان بنووسە.',
                          ),
                        );
                        return;
                      }
                      update(() {
                        sending = true;
                        failure = null;
                      });
                      try {
                        await db.rpc(
                          'seller_request_withdrawal',
                          params: {
                            'p_amount': value,
                            'p_destination': destination.text.trim(),
                            'p_key': key,
                          },
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        await load();
                      } catch (_) {
                        if (ctx.mounted) {
                          update(() {
                            sending = false;
                            failure = t(
                              'Request could not be confirmed. Retry safely or refresh the wallet.',
                              'تعذر تأكيد الطلب. أعد المحاولة أو حدث المحفظة.',
                              'نەتوانرا داواکاری پشتڕاست بکرێتەوە. دووبارە بکەوە یان جزدان نوێ بکەوە.',
                            );
                          });
                        }
                      }
                    },
              child: Text(sending ? '…' : t('Request', 'طلب', 'داواکردن')),
            ),
          ],
        ),
      ),
    );
    amount.dispose();
    destination.dispose();
  }

  Future<void> export() async {
    setState(() => busy = true);
    // Quote fields and prevent spreadsheet formulas in user supplied references.
    String cell(dynamic v) {
      var s = (v ?? '').toString();
      if (RegExp(r'^\s*[=+@-]').hasMatch(s) && num.tryParse(s) == null) {
        s = "'$s";
      }
      return '"${s.replaceAll('"', '""')}"';
    }

    final table = <List<dynamic>>[
      [
        'ZibaExpress seller financial statement',
        'IQD',
        DateTime.now().toUtc().toIso8601String(),
      ],
      ['Period', period == 0 ? 'All time' : 'Last $period days'],
      ['Current available funds', data?['available']],
      [
        'Date UTC',
        'Type',
        'Order / ID',
        'Gross',
        'Discount',
        'Commission',
        'Seller shipping',
        'Net credit',
        'Withdrawal amount',
        'Status',
        'Reference',
      ],
      ...rows('entries')
          .where(inPeriod)
          .map(
            (r) => [
              r['created_at'],
              r['kind'],
              r['number'],
              r['gross'],
              r['discount'],
              r['commission'],
              r['shipping'],
              r['net'],
              '',
              'posted',
              '',
            ],
          ),
      ...rows('withdrawals')
          .where(inPeriod)
          .map(
            (r) => [
              r['created_at'],
              'withdrawal',
              r['id'],
              '',
              '',
              '',
              '',
              '',
              r['amount'],
              r['status'],
              r['reference'],
            ],
          ),
      ['Pending estimates below are NOT available funds'],
      ...rows('pending')
          .where(inPeriod)
          .map(
            (r) => [
              r['created_at'],
              'pending',
              r['number'],
              r['gross'],
              r['discount'],
              r['commission'],
              r['shipping'],
              r['net'],
              '',
              r['status'],
              '',
            ],
          ),
    ];
    try {
      await saveWalletStatement(
        table.map((r) => r.map(cell).join(',')).join('\r\n'),
        'zibaexpress-statement-${DateTime.now().toIso8601String().substring(0, 10)}.csv',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Could not save statement. Try again.',
                'تعذر حفظ الكشف. حاول مجدداً.',
                'نەتوانرا ڕاپۆرت پاشەکەوت بکرێت. دووبارە بکەوە.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget line(String name, dynamic value, {bool debit = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(name)),
        Text(
          money(value),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: debit ? Colors.red.shade700 : null,
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final entries = rows('entries').where(inPeriod).toList(),
        credits = entries.where((r) => r['kind'] == 'settlement').toList(),
        reversals = entries.where((r) => r['kind'] == 'reversal').toList();
    final withdrawals = rows('withdrawals'), pending = rows('pending');
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t('Earnings & wallet', 'الأرباح والمحفظة', 'داهات و جزدان'),
        ),
        actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))],
      ),
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (error != null)
              Card(
                child: ListTile(
                  title: Text(error!),
                  trailing: IconButton(
                    onPressed: load,
                    icon: const Icon(Icons.refresh),
                  ),
                ),
              ),
            if (data == null && error == null) const LinearProgressIndicator(),
            if (data != null) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('Available funds', 'الرصيد المتاح', 'پارەی بەردەست'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
                    Text(
                      money(data!['available']),
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: (data!['available'] as num) > 0
                          ? withdraw
                          : null,
                      icon: const Icon(Icons.account_balance_outlined),
                      label: Text(
                        t(
                          'Request withdrawal',
                          'طلب سحب',
                          'داوای ڕاکێشانی پارە',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      line(
                        t(
                          'Pending settlements · estimated',
                          'التسويات المعلقة · تقديري',
                          'یەکلاییکردنەوەی چاوەڕوان · خەمڵاندن',
                        ),
                        sum(pending, 'net'),
                      ),
                      line(
                        t(
                          'Reserved for withdrawals',
                          'محجوز للسحب',
                          'گیراو بۆ ڕاکێشان',
                        ),
                        sum(
                          withdrawals
                              .where((r) => r['status'] == 'requested')
                              .toList(),
                          'amount',
                        ),
                      ),
                      Text(
                        t(
                          'Pending orders are not cash. COD must be reconciled and the 24-hour return period must end before admin settlement.',
                          'الطلبات المعلقة ليست رصيداً نقدياً. يجب مطابقة التحصيل وانتهاء فترة الإرجاع 24 ساعة قبل التسوية.',
                          'داواکارییە چاوەڕوانەکان پارەی بەردەست نین. پێویستە پارەی وەرگیراو بپشکنرێت و ماوەی ٢٤ کاتژمێری گەڕاندنەوە تەواو بێت.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      value: period,
                      items: [
                        DropdownMenuItem(
                          value: 0,
                          child: Text(t('All time', 'كل الوقت', 'هەموو کاتێک')),
                        ),
                        DropdownMenuItem(
                          value: 30,
                          child: Text(
                            t(
                              'Last 30 days',
                              'آخر 30 يوماً',
                              '٣٠ ڕۆژی ڕابردوو',
                            ),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 90,
                          child: Text(
                            t(
                              'Last 90 days',
                              'آخر 90 يوماً',
                              '٩٠ ڕۆژی ڕابردوو',
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => period = v!),
                    ),
                  ),
                  IconButton(
                    tooltip: t(
                      'Download CSV statement',
                      'تنزيل كشف CSV',
                      'داگرتنی ڕاپۆرتی CSV',
                    ),
                    onPressed: busy ? null : export,
                    icon: const Icon(Icons.download_outlined),
                  ),
                ],
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      line(
                        t(
                          'Settled gross sales',
                          'إجمالي المبيعات المسواة',
                          'کۆی فرۆشتنی یەکلاکراوە',
                        ),
                        sum(credits, 'gross'),
                      ),
                      line(
                        t('Discounts', 'الخصومات', 'داشکاندنەکان'),
                        sum(entries, 'discount'),
                        debit: true,
                      ),
                      line(
                        t(
                          'Platform commission',
                          'عمولة المنصة',
                          'کۆمسیۆنی پلاتفۆرم',
                        ),
                        sum(entries, 'commission'),
                        debit: true,
                      ),
                      line(
                        t(
                          'Seller shipping fees',
                          'رسوم شحن البائع',
                          'کرێی گواستنەوەی فرۆشیار',
                        ),
                        sum(entries, 'shipping'),
                        debit: true,
                      ),
                      line(
                        t(
                          'Returned / refunded gross',
                          'إجمالي المرتجع / المسترد',
                          'کۆی گەڕاوە / پارەگەڕاوە',
                        ),
                        -sum(reversals, 'gross'),
                        debit: true,
                      ),
                      const Divider(),
                      line(
                        t('Net earnings', 'صافي الأرباح', 'داهاتی پاک'),
                        sum(entries, 'net'),
                      ),
                      line(
                        t(
                          'Paid withdrawals',
                          'السحوبات المدفوعة',
                          'پارەی ڕاکێشراو',
                        ),
                        sum(
                          withdrawals
                              .where(
                                (r) => r['status'] == 'paid' && inPeriod(r),
                              )
                              .toList(),
                          'amount',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Text(
                t(
                  'Pending settlements',
                  'التسويات المعلقة',
                  'یەکلاییکردنەوەی چاوەڕوان',
                ),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (pending.isEmpty)
                Text(
                  t(
                    'No pending settlements.',
                    'لا توجد تسويات معلقة.',
                    'هیچ یەکلاییکردنەوەیەکی چاوەڕوان نییە.',
                  ),
                ),
              ...pending.map(
                (r) => Card(
                  child: ExpansionTile(
                    title: Text('#ZE-${r['number']}'),
                    subtitle: Text(money(r['net'])),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            line(t('Gross', 'الإجمالي', 'کۆ'), r['gross']),
                            line(
                              t('Discount', 'الخصم', 'داشکاندن'),
                              r['discount'],
                            ),
                            line(
                              t('Commission', 'العمولة', 'کۆمسیۆن'),
                              r['commission'],
                            ),
                            line(
                              t('Shipping', 'الشحن', 'گواستنەوە'),
                              r['shipping'],
                            ),
                            Text(
                              r['return_hold'] == true
                                  ? t(
                                      'Return under review — settlement held',
                                      'إرجاع قيد المراجعة — التسوية معلقة',
                                      'گەڕاندنەوە لە پشکنینە — پارە ڕاگیراوە',
                                    )
                                  : r['cod_received'] == true
                                  ? t(
                                      'COD reconciled',
                                      'تمت مطابقة التحصيل',
                                      'پارەی وەرگیراو پشکنرا',
                                    )
                                  : t(
                                      'Awaiting COD reconciliation',
                                      'بانتظار مطابقة التحصيل',
                                      'چاوەڕوانی پشکنینی پارەی وەرگیراو',
                                    ),
                            ),
                            Text(
                              '${t('Return window ends', 'تنتهي فترة الإرجاع', 'ماوەی گەڕاندنەوە تەواو دەبێت')}: ${date(r['release_after'])}',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                t('Payout history', 'سجل الدفعات', 'مێژووی پارەدان'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (withdrawals.isEmpty)
                Text(
                  t(
                    'No withdrawal requests yet.',
                    'لا توجد طلبات سحب بعد.',
                    'هێشتا داوای ڕاکێشانی پارە نییە.',
                  ),
                ),
              ...withdrawals
                  .where(inPeriod)
                  .map(
                    (r) => Card(
                      child: ListTile(
                        title: Text(
                          '${money(r['amount'])} · ${status(r['status'])}',
                        ),
                        subtitle: Text(
                          '${date(r['created_at'])}\n${r['reference']}\n${r['note']}',
                        ),
                      ),
                    ),
                  ),
              const SizedBox(height: 16),
              Text(
                t(
                  'Settlement activity',
                  'حركة التسويات',
                  'جووڵەی یەکلاییکردنەوە',
                ),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (entries.isEmpty)
                Text(
                  t(
                    'No posted earnings in this period.',
                    'لا أرباح مسجلة في هذه الفترة.',
                    'لە ئەم ماوەیەدا داهاتی تۆمارکراو نییە.',
                  ),
                ),
              ...entries.map(
                (r) => Card(
                  child: ListTile(
                    title: Text('#ZE-${r['number']} · ${status(r['kind'])}'),
                    subtitle: Text(date(r['created_at'])),
                    trailing: Text(
                      money(r['net']),
                      style: TextStyle(
                        color: (r['net'] as num) < 0
                            ? Colors.red.shade700
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
