import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';

import 'seller_auth.dart';
import 'seller_language.dart';

class SellerInventory extends StatefulWidget {
  const SellerInventory({super.key, this.lowStockOnly = false});
  final bool lowStockOnly;
  @override
  State<SellerInventory> createState() => _InventoryState();
}

class _InventoryState extends State<SellerInventory> {
  Map<String, dynamic>? data;
  String query = '', error = '';
  late bool lowOnly = widget.lowStockOnly;
  bool busy = false;
  Timer? timer;
  final searchController = TextEditingController();
  Future<void> scan() async {
    try {
      final code = await const MethodChannel('zibaexpress/seller_photo')
          .invokeMethod<String>('scanBarcode');
      if (mounted && code != null) {
        searchController.text = code;
        setState(() => query = code.trim());
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Scanner unavailable. Enter the barcode or use a Bluetooth scanner.',
                'الماسح غير متاح. أدخل الباركود يدوياً.',
                'سکانەر بەردەست نییە. بارکۆد بنووسە.',
              ),
            ),
          ),
        );
      }
    }
  }

  String t(String en, String ar, String ku) =>
      switch (SellerLanguage.of(context).code) {
        'ar' => ar,
        'ckb' => ku,
        _ => en,
      };
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 20), (_) => load());
  }

  @override
  void dispose() {
    timer?.cancel();
    searchController.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final next = Map<String, dynamic>.from(await db.rpc('seller_inventory'));
      if (mounted) {
        setState(() {
          data = next;
          error = '';
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  List<Map<String, dynamic>> get warehouses =>
      List<Map<String, dynamic>>.from(data?['warehouses'] ?? []);
  Future<void> run(Future<dynamic> Function() fn) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await fn();
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> warehouse() async {
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('New warehouse', 'مخزن جديد', 'کۆگای نوێ')),
        content: TextField(
          controller: c,
          maxLength: 80,
          decoration: InputDecoration(labelText: t('Name', 'الاسم', 'ناو')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Cancel', 'إلغاء', 'پاشگەزبوونەوە')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: Text(t('Create', 'إنشاء', 'دروستکردن')),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      await run(
        () => db.rpc('seller_create_warehouse', params: {'p_name': name}),
      );
    }
  }

  Future<void> adjust(
    Map<String, dynamic> item, {
    bool transfer = false,
  }) async {
    if (warehouses.isEmpty) return;
    String source = warehouses.first['id'], target = warehouses.last['id'];
    final quantity = TextEditingController(), reason = TextEditingController();
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(
            transfer
                ? t('Transfer stock', 'نقل المخزون', 'گواستنەوەی کۆگا')
                : t('Adjust stock', 'تعديل المخزون', 'گۆڕینی کۆگا'),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: source,
                  isExpanded: true,
                  items: warehouses
                      .map(
                        (w) => DropdownMenuItem<String>(
                          value: w['id'],
                          child: Text(w['name']),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => update(() => source = v!),
                  decoration: InputDecoration(
                    labelText: t('From warehouse', 'من المخزن', 'لە کۆگا'),
                  ),
                ),
                if (transfer)
                  DropdownButtonFormField<String>(
                    initialValue: target,
                    isExpanded: true,
                    items: warehouses
                        .map(
                          (w) => DropdownMenuItem<String>(
                            value: w['id'],
                            child: Text(w['name']),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => update(() => target = v!),
                    decoration: InputDecoration(
                      labelText: t('To warehouse', 'إلى المخزن', 'بۆ کۆگا'),
                    ),
                  ),
                TextField(
                  controller: quantity,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: transfer
                        ? t('Quantity', 'الكمية', 'ژمارە')
                        : t(
                            'Change (+10 or -2)',
                            'التغيير (+10 أو -2)',
                            'گۆڕان (+10 یان -2)',
                          ),
                  ),
                ),
                TextField(
                  controller: reason,
                  maxLength: 250,
                  decoration: InputDecoration(
                    labelText: t('Reason', 'السبب', 'هۆکار'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('Cancel', 'إلغاء', 'پاشگەزبوونەوە')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('Save', 'حفظ', 'پاشەکەوت')),
            ),
          ],
        ),
      ),
    );
    if (yes == true) {
      await run(
        () => db.rpc(
          'seller_inventory_change',
          params: {
            'p_variant': item['id'],
            'p_warehouse': source,
            'p_delta': transfer
                ? -(int.tryParse(quantity.text) ?? 0).abs()
                : int.tryParse(quantity.text),
            'p_reason': reason.text,
            'p_target': transfer ? target : null,
          },
        ),
      );
    }
  }

  Future<void> settings(Map<String, dynamic> item) async {
    final barcode = TextEditingController(text: item['barcode'] ?? ''),
        threshold = TextEditingController(text: '${item['threshold']}');
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Stock settings', 'إعدادات المخزون', 'ڕێکخستنی کۆگا')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: barcode,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: t('Barcode', 'الباركود', 'بارکۆد'),
              ),
            ),
            TextField(
              controller: threshold,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: t(
                  'Low-stock alert at',
                  'تنبيه المخزون عند',
                  'ئاگادارکردنەوە لە',
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('Cancel', 'إلغاء', 'پاشگەزبوونەوە')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('Save', 'حفظ', 'پاشەکەوت')),
          ),
        ],
      ),
    );
    if (yes == true) {
      await run(
        () => db.rpc(
          'seller_inventory_settings',
          params: {
            'p_variant': item['id'],
            'p_barcode': barcode.text,
            'p_threshold': int.tryParse(threshold.text),
          },
        ),
      );
    }
  }

  Future<void> history(Map<String, dynamic> item) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .75,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: db
              .from('seller_stock_history')
              .select()
              .eq('variant_id', item['id'])
              .order('id', ascending: false)
              .limit(100),
          builder: (ctx, s) {
            if (s.hasError) {
              return Center(
                child: Text(
                  t(
                    'Could not load history',
                    'تعذر تحميل السجل',
                    'تۆمار بارنەکرا',
                  ),
                ),
              );
            }
            if (!s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
              children: [
                ListTile(
                  title: Text(
                    t(
                      'Latest 100 stock changes',
                      'آخر 100 تغيير',
                      'دوا 100 گۆڕان',
                    ),
                  ),
                ),
                ...s.data!.map(
                  (r) => ListTile(
                    leading: Text(
                      '${(r['delta'] as num) > 0 ? '+' : ''}${r['delta']}',
                      style: TextStyle(
                        color: (r['delta'] as num) > 0
                            ? Colors.green
                            : Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    title: Text(r['reason']),
                    subtitle: Text(
                      '${r['created_at']} • ${warehouses.where((w) => w['id'] == r['warehouse_id']).map((w) => w['name']).join()}',
                    ),
                    trailing: Text('${r['balance']}'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = List<Map<String, dynamic>>.from(data?['items'] ?? []);
    final low = items
        .where((r) => (r['stock'] as num) <= (r['threshold'] as num))
        .length;
    final visible = items
        .where(
          (r) =>
              (!lowOnly || (r['stock'] as num) <= (r['threshold'] as num)) &&
              '${r['name']} ${r['sku']} ${r['barcode'] ?? ''} ${r['attributes']}'
                  .toLowerCase()
                  .contains(query.toLowerCase()),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Inventory', 'المخزون', 'کۆگا')),
        actions: [
          IconButton(
            tooltip: t('Add warehouse', 'إضافة مخزن', 'زیادکردنی کۆگا'),
            onPressed: busy ? null : warehouse,
            icon: const Icon(Icons.warehouse_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (busy) const LinearProgressIndicator(),
            if (error.isNotEmpty)
              ListTile(
                title: Text(
                  t(
                    'Unable to refresh inventory',
                    'تعذر تحديث المخزون',
                    'کۆگا نوێ نەکرایەوە',
                  ),
                ),
                subtitle: Text(error),
                trailing: IconButton(
                  onPressed: load,
                  icon: const Icon(Icons.refresh),
                ),
              ),
            if (data == null && error.isEmpty)
              const Center(child: CircularProgressIndicator()),
            Text(
              t(
                '$low variants need restocking • ${warehouses.length} warehouses',
                '$low أصناف منخفضة • ${warehouses.length} مخازن',
                '$low جۆر کەمە • ${warehouses.length} کۆگا',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: searchController,
              onChanged: (v) => setState(() => query = v.trim()),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.qr_code_scanner),
                suffixIcon:
                    !kIsWeb && defaultTargetPlatform == TargetPlatform.android
                    ? IconButton(
                        tooltip: t(
                          'Scan barcode',
                          'مسح الباركود',
                          'سکانکردنی بارکۆد',
                        ),
                        onPressed: scan,
                        icon: const Icon(Icons.camera_alt_outlined),
                      )
                    : null,
                labelText: t(
                  'Search / scan barcode or SKU',
                  'بحث / مسح باركود أو SKU',
                  'گەڕان / سکانکردنی بارکۆد یان SKU',
                ),
                helperText: t(
                  'USB / Bluetooth scanners can type here',
                  'يمكن استخدام ماسح USB أو Bluetooth',
                  'سکانەری USB / Bluetooth لێرە بەکاربهێنە',
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilterChip(
                label: Text(t('Low stock', 'مخزون منخفض', 'کۆگای کەم')),
                selected: lowOnly,
                onSelected: (v) => setState(() => lowOnly = v),
              ),
            ),
            if (data != null && visible.isEmpty)
              Padding(
                padding: const EdgeInsets.all(30),
                child: Text(
                  t(
                    'No matching published variants',
                    'لا توجد أصناف منشورة مطابقة',
                    'هیچ جۆرێکی بڵاوکراوە نییە',
                  ),
                ),
              ),
            ...visible.map(
              (r) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              r['name'],
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Text(
                            '${r['stock']}',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color:
                                  (r['stock'] as num) <= (r['threshold'] as num)
                                  ? Colors.red
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'SKU: ${r['sku']}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if ((r['attributes'] as Map).isNotEmpty)
                        Text((r['attributes'] as Map).values.join(' · ')),
                      Wrap(
                        spacing: 12,
                        children: warehouses.map((w) {
                          final q = (r['locations'] as List).where(
                            (q) => q['warehouse_id'] == w['id'],
                          );
                          return Text(
                            '${w['name']}: ${q.isEmpty ? 0 : q.first['quantity']}',
                          );
                        }).toList(),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: busy ? null : () => adjust(r),
                            child: Text(t('Adjust', 'تعديل', 'گۆڕین')),
                          ),
                          TextButton(
                            onPressed: busy || warehouses.length < 2
                                ? null
                                : () => adjust(r, transfer: true),
                            child: Text(t('Transfer', 'نقل', 'گواستنەوە')),
                          ),
                          IconButton(
                            tooltip: t('Settings', 'الإعدادات', 'ڕێکخستن'),
                            onPressed: busy ? null : () => settings(r),
                            icon: const Icon(Icons.tune),
                          ),
                          IconButton(
                            tooltip: t('History', 'السجل', 'تۆمار'),
                            onPressed: () => history(r),
                            icon: const Icon(Icons.history),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
