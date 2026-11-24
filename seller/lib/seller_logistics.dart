import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'seller_auth.dart';
import 'seller_language.dart';
import 'order_print.dart' if (dart.library.html) 'order_print_web.dart';

class SellerLogistics extends StatefulWidget {
  const SellerLogistics({
    super.key,
    required this.order,
    required this.store,
    required this.onChanged,
  });
  final Map<String, dynamic> order, store;
  final Future<void> Function() onChanged;
  @override
  State<SellerLogistics> createState() => _LogisticsState();
}

class _LogisticsState extends State<SellerLogistics> {
  Map<String, dynamic>? data;
  String? error;
  bool busy = false;
  Timer? timer;
  String t(String a, String b, String c) =>
      switch (SellerLanguage.of(context).code) {
        'ar' => b,
        'ckb' => c,
        _ => a,
      };
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 15), (_) => load());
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
      final r = Map<String, dynamic>.from(
        await db
            .rpc('seller_logistics', params: {'p_order': widget.order['id']})
            .timeout(const Duration(seconds: 20)),
      );
      if (mounted) {
        setState(() {
          data = r;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'Delivery details could not load. Retry.',
            'تعذر تحميل تفاصيل التوصيل. أعد المحاولة.',
            'زانیاری گەیاندن بارنەکرا. دووبارە بکەوە.',
          ),
        );
      }
    } finally {
      fetching = false;
    }
  }

  Future<void> action(Future<dynamic> Function() fn) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await fn();
      await load();
      await widget.onChanged();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String date(dynamic v) {
    final d = DateTime.tryParse('$v');
    if (d == null) return '—';
    final local = d.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  Future<void> request() async {
    final parcels = TextEditingController(text: '1'),
        weight = TextEditingController(),
        address = TextEditingController(
          text: widget.store['pickup_address'] as String? ?? '',
        ),
        note = TextEditingController();
    final form = GlobalKey<FormState>();
    bool packed = false;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(t('Request pickup', 'طلب استلام', 'داوای وەرگرتن')),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: parcels,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: t(
                        'Number of parcels',
                        'عدد الطرود',
                        'ژمارەی پاکەت',
                      ),
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return n == null || n < 1 || n > 50
                          ? t('Enter 1–50', 'أدخل 1–50', '1–50 بنووسە')
                          : null;
                    },
                  ),
                  TextFormField(
                    controller: weight,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: t(
                        'Total weight (kg), optional',
                        'الوزن الإجمالي (كغم)، اختياري',
                        'کێشی گشتی (کگ)، ئارەزوومەندانە',
                      ),
                    ),
                    validator: (v) {
                      if ((v ?? '').isEmpty) return null;
                      final n = num.tryParse(v!);
                      return n == null || n <= 0 || n > 10000
                          ? t('Invalid weight', 'وزن غير صالح', 'کێشی نادروست')
                          : null;
                    },
                  ),
                  TextFormField(
                    controller: address,
                    maxLength: 500,
                    decoration: InputDecoration(
                      labelText: t(
                        'Store pickup address',
                        'عنوان الاستلام من المتجر',
                        'ناونیشانی وەرگرتن لە فرۆشگا',
                      ),
                    ),
                    validator: (v) => (v ?? '').trim().length < 5
                        ? t(
                            'Enter pickup address',
                            'أدخل عنوان الاستلام',
                            'ناونیشان بنووسە',
                          )
                        : null,
                  ),
                  TextFormField(
                    controller: note,
                    maxLength: 500,
                    decoration: InputDecoration(
                      labelText: t(
                        'Pickup instructions',
                        'تعليمات الاستلام',
                        'ڕێنمایی وەرگرتن',
                      ),
                    ),
                  ),
                  CheckboxListTile(
                    value: packed,
                    onChanged: (v) => set(() => packed = v!),
                    title: Text(
                      t(
                        'Items checked, sealed and ready',
                        'تم فحص المنتجات وتغليفها وهي جاهزة',
                        'کاڵاکان پشکنراون و پاکەتکراون و ئامادەن',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('Cancel', 'إلغاء', 'پاشگەزبوونەوە')),
            ),
            FilledButton(
              onPressed: packed
                  ? () {
                      if (form.currentState!.validate()) {
                        Navigator.pop(ctx, true);
                      }
                    }
                  : null,
              child: Text(t('Request pickup', 'طلب استلام', 'داوای وەرگرتن')),
            ),
          ],
        ),
      ),
    );
    if (yes == true) {
      await action(
        () => db.rpc(
          'seller_request_pickup',
          params: {
            'p_order': widget.order['id'],
            'p_parcels': int.parse(parcels.text),
            'p_weight': num.tryParse(weight.text),
            'p_address': address.text,
            'p_note': note.text,
          },
        ),
      );
    }
  }

  Future<void> resolution(String kind) async {
    final c = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          t('Request admin review', 'طلب مراجعة الإدارة', 'داوای پێداچوونەوە'),
        ),
        content: TextField(
          controller: c,
          maxLength: 500,
          decoration: InputDecoration(
            labelText: t(
              'Reason / instructions',
              'السبب / التعليمات',
              'هۆکار / ڕێنمایی',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Cancel', 'إلغاء', 'پاشگەزبوونەوە')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(t('Send request', 'إرسال الطلب', 'ناردنی داوا')),
          ),
        ],
      ),
    );
    if (note != null) {
      await action(
        () => db.rpc(
          'seller_delivery_resolution',
          params: {
            'p_order': widget.order['id'],
            'p_action': kind,
            'p_note': note,
          },
        ),
      );
    }
  }

  Future<void> label(Map p) async {
    String esc(dynamic v) => const HtmlEscape().convert('$v');
    final id = widget.order['id'].toString();
    final seller = db.auth.currentUser!.id;
    final html =
        '<!doctype html><html><head><meta charset="utf-8"><style>@page{size:A6;margin:8mm}body{font:16px Arial;color:#111}.label{page-break-after:always;border:2px solid #111;padding:16px}h1{font-size:24px}p{overflow-wrap:anywhere}</style></head><body>${List.generate(p['parcels'] as int, (i) => '<section class="label"><h1>ZibaExpress</h1><h2>ZE-${esc(widget.order['number'])} · ${i + 1}/${p['parcels']}</h2><p>${esc(widget.store['store_name'])}</p><p>Pickup: ${esc(p['pickup_address'])}</p><p>Reference: ${esc(id)}/${esc(seller)}/${i + 1}</p><p>Weight (all parcels): ${esc(p['weight_kg'] ?? "—")} kg</p><p>Internal pickup label. ZibaExpress attaches the customer delivery label after collection.</p></section>').join()}</body></html>';
    try {
      await printSellerDocument(
        html,
        'ZibaExpress-pickup-${widget.order['number']}',
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'Could not open printing',
            'تعذر فتح الطباعة',
            'چاپکردن نەکرایەوە',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = data?['pickup'] as Map?;
    final d = data?['delivery'] as Map? ?? {};
    final eligible =
        ['placed', 'confirmed', 'preparing'].contains(widget.order['status']) &&
        widget.order['preparing_at'] != null &&
        widget.order['cancellation_decision'] != 'requested';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t(
                'Delivery & logistics',
                'التوصيل والخدمات اللوجستية',
                'گەیاندن و لۆجستیک',
              ),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              TextButton(
                onPressed: load,
                child: Text(error!, style: const TextStyle(color: Colors.red)),
              ),
            if (data == null && error == null) const LinearProgressIndicator(),
            if (data != null &&
                p == null &&
                ![
                  'placed',
                  'confirmed',
                  'preparing',
                ].contains(widget.order['status']))
              Text(
                t(
                  'No pickup record for this earlier order.',
                  'لا يوجد سجل استلام لهذا الطلب السابق.',
                  'تۆماری وەرگرتن بۆ ئەم داواکارییەی پێشوو نییە.',
                ),
              ),
            if (data != null &&
                p == null &&
                [
                  'placed',
                  'confirmed',
                  'preparing',
                ].contains(widget.order['status'])) ...[
              Text(
                t(
                  'Pack the items, then ask ZibaExpress to collect them.',
                  'جهّز المنتجات ثم اطلب من ZibaExpress استلامها.',
                  'کاڵاکان پاکەت بکە، پاشان داوای وەرگرتن بکە.',
                ),
              ),
              FilledButton.icon(
                onPressed: eligible && !busy ? request : null,
                icon: const Icon(Icons.local_shipping_outlined),
                label: Text(t('Request pickup', 'طلب استلام', 'داوای وەرگرتن')),
              ),
              if (!eligible)
                Text(
                  t(
                    'Available after accepting the order and starting preparation.',
                    'متاح بعد قبول الطلب وبدء التجهيز.',
                    'دوای پشتڕاستکردنەوە و دەستپێکردنی ئامادەکردن بەردەستە.',
                  ),
                ),
            ],
            if (p != null) ...[
              Text(
                p['collected_at'] != null
                    ? t(
                        'Collected by ZibaExpress',
                        'تم الاستلام بواسطة ZibaExpress',
                        'وەرگیراوە',
                      )
                    : p['scheduled_at'] != null
                    ? t(
                        'Pickup scheduled',
                        'تم تحديد موعد الاستلام',
                        'کاتی وەرگرتن دیاریکرا',
                      )
                    : t(
                        'Pickup requested · Awaiting admin',
                        'طلب استلام · بانتظار الإدارة',
                        'داواکرا · چاوەڕوانی بەڕێوەبەر',
                      ),
              ),
              Text('${t('Parcels', 'الطرود', 'پاکەت')}: ${p['parcels']}'),
              Text('${p['pickup_address']}'),
              if (p['scheduled_at'] != null)
                Text(
                  '${t('Pickup time', 'موعد الاستلام', 'کاتی وەرگرتن')}: ${date(p['scheduled_at'])}',
                ),
              if (p['driver_name'] != null)
                SelectableText(
                  '${p['driver_name']} · ${p['driver_phone'] ?? ""}',
                ),
              if (p['collected_at'] != null)
                Text(
                  '${t('Collected', 'تم الاستلام', 'وەرگیرا')}: ${date(p['collected_at'])}',
                ),
              if ('${p['admin_note']}'.isNotEmpty)
                Text(
                  '${p['admin_note']}',
                  style: const TextStyle(color: Colors.red),
                ),
              OutlinedButton.icon(
                onPressed: () => label(p),
                icon: const Icon(Icons.print_outlined),
                label: Text(
                  t(
                    'Print parcel labels',
                    'طباعة ملصقات الطرود',
                    'چاپی لیبێڵی پاکەت',
                  ),
                ),
              ),
              if (data?['status'] == 'failed_delivery' &&
                  p['resolution_decision'] != 'requested')
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: busy ? null : () => resolution('retry'),
                      child: Text(
                        t(
                          'Request retry',
                          'طلب إعادة التوصيل',
                          'داوای دووبارە گەیاندن',
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: busy ? null : () => resolution('return'),
                      child: Text(
                        t(
                          'Request return to store',
                          'طلب الإرجاع للمتجر',
                          'داوای گەڕاندنەوە',
                        ),
                      ),
                    ),
                  ],
                ),
              if (p['resolution_decision'] == 'requested')
                Text(
                  t(
                    'Resolution request awaiting admin',
                    'طلب الحل بانتظار الإدارة',
                    'داواکاری چاوەڕوانی بەڕێوەبەرە',
                  ),
                ),
            ],
            for (final entry in [
              ('courier', t('Courier', 'شركة التوصيل', 'کۆمپانیای گەیاندن')),
              ('driver_name', t('Delivery driver', 'سائق التوصيل', 'شۆفێر')),
              ('tracking_number', t('Tracking', 'التتبع', 'شوێنکەوتن')),
              (
                'estimated_date',
                t(
                  'Estimated delivery',
                  'التسليم المتوقع',
                  'گەیاندنی پێشبینیکراو',
                ),
              ),
              (
                'customer_note',
                t('Delivery note', 'ملاحظة التوصيل', 'تێبینی گەیاندن'),
              ),
            ])
              if ('${d[entry.$1] ?? ''}'.isNotEmpty)
                SelectableText('${entry.$2}: ${d[entry.$1]}'),
          ],
        ),
      ),
    );
  }
}
