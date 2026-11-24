import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'seller_auth.dart';
import 'seller_inventory.dart';
import 'seller_language.dart';
import 'seller_product_editor.dart';
import 'seller_product_preview.dart';

typedef ProductRow = Map<String, dynamic>;
String productText(BuildContext c, String en, String ar, String ku) =>
    switch (SellerLanguage.of(c).code) {
      'ar' => ar,
      'ckb' => ku,
      _ => en,
    };

class SellerProducts extends StatefulWidget {
  const SellerProducts({super.key, this.initialFilter = 'all'});
  final String initialFilter;
  @override
  State<SellerProducts> createState() => _SellerProductsState();
}

class _SellerProductsState extends State<SellerProducts> {
  late Future<List<ProductRow>> records = load();
  final selected = <String>{};
  String query = '';
  late String filter = widget.initialFilter;
  bool busy = false;
  Future<List<ProductRow>> load() async {
    final all = <ProductRow>[];
    for (var offset = 0; ; offset += 500) {
      final page = await db
          .from('seller_product_submissions')
          .select()
          .eq('seller_id', db.auth.currentUser!.id)
          .order('created_at', ascending: false)
          .order('id')
          .range(offset, offset + 499);
      all.addAll(page);
      if (page.length < 500) return all;
    }
  }

  String t(String en, String ar, String ku) => productText(context, en, ar, ku);
  Future<void> refresh() async {
    final next = load();
    setState(() {
      records = next;
      selected.clear();
    });
    try {
      await next;
    } catch (_) {
      /* Retry UI preserves filters. */
    }
  }

  Future<void> edit([ProductRow? row, bool duplicate = false]) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SellerProductEditor(product: row, duplicate: duplicate),
      ),
    );
    if (mounted) await refresh();
  }

  Future<void> action(String kind, List<String> ids) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          kind == 'delete'
              ? t(
                  'Move to Trash?',
                  'نقل إلى سلة المحذوفات؟',
                  'بگوازرێتەوە بۆ سەبەتەی سڕاوە؟',
                )
              : kind == 'archive'
              ? t(
                  'Archive products?',
                  'أرشفة المنتجات؟',
                  'کاڵاکان ئەرشیف بکرێن؟',
                )
              : t(
                  'Restore as drafts?',
                  'استعادة كمسودات؟',
                  'وەک ڕەشنووس بگەڕێتەوە؟',
                ),
        ),
        content: Text(
          t(
            'These products will be hidden from customers. Restored products need review before publishing.',
            'ستُخفى هذه المنتجات عن العملاء. المنتجات المستعادة تحتاج مراجعة قبل النشر.',
            'ئەم کاڵایانە لە کڕیار دەشاردرێنەوە. کاڵای گەڕاوە پێویستی بە پێداچوونەوەیە.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t('Cancel', 'إلغاء', 'پاشگەزبوونەوە')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t('Confirm', 'تأكيد', 'پشتڕاستکردنەوە')),
          ),
        ],
      ),
    );
    if (yes != true) return;
    setState(() => busy = true);
    try {
      await db.rpc(
        'seller_product_action',
        params: {'p_ids': ids, 'p_action': kind},
      );
      await refresh();
    } catch (e) {
      message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void message(Object e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is PostgrestException
                ? e.message
                : t(
                    'Could not save. Check your connection and retry.',
                    'تعذر الحفظ. تحقق من الاتصال وأعد المحاولة.',
                    'نەتوانرا پاشەکەوت بکرێت. پەیوەندی بپشکنە و دووبارە بکەوە.',
                  ),
          ),
        ),
      );
    }
  }

  Future<void> bulk() async {
    final percent = TextEditingController();
    String? category;
    List<ProductRow> cats;
    try {
      cats = await db
          .from('categories')
          .select('id,name')
          .eq('active', true)
          .order('position');
    } catch (e) {
      message(e);
      return;
    }
    if (!mounted) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(t('Bulk edit', 'تعديل جماعي', 'دەستکاریی کۆمەڵ')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t(
                    'Changes save as drafts. Submit each product for review when ready. Discounts use the regular price, not an existing discounted price.',
                    'تُحفظ التغييرات كمسودات. أرسل كل منتج للمراجعة. يُحسب الخصم من السعر الأصلي.',
                    'گۆڕانکارییەکان وەک ڕەشنووس پاشەکەوت دەکرێن. هەر کاڵایەک بۆ پێداچوونەوە بنێرە. داشکاندن لە نرخی بنەڕەتییە.',
                  ),
                ),
                TextField(
                  controller: percent,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: t(
                      'Discount % (0–70, optional)',
                      'الخصم % (0–70، اختياري)',
                      'داشکاندن % (٠–٧٠، ئارەزوومەندانە)',
                    ),
                  ),
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: t(
                      'Category (optional)',
                      'الفئة (اختياري)',
                      'پۆل (ئارەزوومەندانە)',
                    ),
                  ),
                  items: cats
                      .map(
                        (r) => DropdownMenuItem(
                          value: r['id'] as String,
                          child: Text(
                            '${r['name'][SellerLanguage.of(context).code] ?? r['name']['en']}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => set(() => category = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t('Cancel', 'إلغاء', 'پاشگەزبوونەوە')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(
                t('Save drafts', 'حفظ المسودات', 'پاشەکەوتی ڕەشنووس'),
              ),
            ),
          ],
        ),
      ),
    );
    if (yes == true && mounted) {
      final p = percent.text.trim().isEmpty ? null : int.tryParse(percent.text);
      if ((percent.text.isNotEmpty && (p == null || p < 0 || p > 70)) ||
          (p == null && category == null)) {
        message(
          const PostgrestException(
            message: 'Choose a category or enter 0–70%.',
          ),
        );
      } else {
        setState(() => busy = true);
        try {
          await db.rpc(
            'seller_bulk_product_update',
            params: {
              'p_ids': selected.toList(),
              'p_percent': p,
              'p_category': category,
            },
          );
          await refresh();
        } catch (e) {
          message(e);
        } finally {
          if (mounted) setState(() => busy = false);
        }
      }
    }
    percent.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        key: const PageStorageKey('seller-management'),
        padding: const EdgeInsets.all(12),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t(
                    'Product management',
                    'إدارة المنتجات',
                    'بەڕێوەبردنی کاڵاکان',
                  ),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              FilledButton(
                onPressed: busy ? null : () => edit(),
                child: Text(t('+ Add', '+ إضافة', '+ زیادکردن')),
              ),
            ],
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SellerInventory()),
            ),
            icon: const Icon(Icons.inventory_2_outlined),
            label: Text(
              t(
                'Inventory & warehouses',
                'المخزون والمخازن',
                'کۆگا و مەخزەنەکان',
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: (v) => setState(() => query = v.toLowerCase().trim()),
            decoration: InputDecoration(
              hintText: t(
                'Search name, brand or SKU',
                'ابحث بالاسم أو العلامة أو SKU',
                'گەڕان بە ناو، براند یان SKU',
              ),
              prefixIcon: const Icon(Icons.search),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in [
                  'all',
                  'draft',
                  'pending',
                  'approved',
                  'rejected',
                  'archived',
                  'deleted',
                ])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      label: Text(status(f)),
                      selected: filter == f,
                      onSelected: (_) => setState(() {
                        filter = f;
                        selected.clear();
                      }),
                    ),
                  ),
              ],
            ),
          ),
          if (selected.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Text('${selected.length}/100'),
                  if (filter != 'deleted' && filter != 'archived')
                    OutlinedButton(
                      onPressed: busy ? null : bulk,
                      child: Text(
                        t('Bulk edit', 'تعديل جماعي', 'دەستکاریی کۆمەڵ'),
                      ),
                    ),
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => action(
                            filter == 'deleted' || filter == 'archived'
                                ? 'restore'
                                : 'archive',
                            selected.toList(),
                          ),
                    child: Text(
                      filter == 'deleted' || filter == 'archived'
                          ? t('Restore', 'استعادة', 'گەڕاندنەوە')
                          : t('Archive', 'أرشفة', 'ئەرشیف'),
                    ),
                  ),
                  if (filter != 'deleted')
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => action('delete', selected.toList()),
                      child: Text(t('Delete', 'حذف', 'سڕینەوە')),
                    ),
                ],
              ),
            ),
          FutureBuilder<List<ProductRow>>(
            future: records,
            builder: (context, s) {
              if (s.hasError) {
                return TextButton(
                  onPressed: refresh,
                  child: Text(
                    t(
                      'Could not load. Retry',
                      'تعذر التحميل. أعد المحاولة',
                      'بار نەکرا. دووبارە بکەوە',
                    ),
                  ),
                );
              }
              if (!s.hasData) return const SellerProductGrid();
              final rows = s.data!
                  .where(
                    (r) =>
                        (filter == 'all'
                            ? !['deleted', 'archived'].contains(r['status'])
                            : r['status'] == filter) &&
                        ('${r['name']} ${r['details']} ${r['variants']}')
                            .toLowerCase()
                            .contains(query),
                  )
                  .toList();
              if (rows.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    t(
                      'No products in this view. Add a product or change your filters.',
                      'لا توجد منتجات هنا. أضف منتجاً أو غيّر التصفية.',
                      'لێرە کاڵا نییە. کاڵایەک زیاد بکە یان فلتەر بگۆڕە.',
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (final r in rows)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          children: [
                            Checkbox(
                              value: selected.contains(r['id']),
                              onChanged: busy
                                  ? null
                                  : (v) => setState(() {
                                      if (v == true && selected.length < 100) {
                                        selected.add(r['id']);
                                      } else {
                                        selected.remove(r['id']);
                                      }
                                    }),
                            ),
                            if (r['photo_path'] != null)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  db.storage
                                      .from('seller-product-photos')
                                      .getPublicUrl(r['photo_path']),
                                  width: 54,
                                  height: 62,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) =>
                                      const SizedBox(width: 54),
                                ),
                              ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                onTap: busy || r['status'] == 'deleted'
                                    ? null
                                    : () => edit(r),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r['name'],
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '${r['price']} IQD · ${r['stock']}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    Text(
                                      status(r['status']),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                    ),
                                    if (r['product_id'] != null &&
                                        r['status'] != 'approved' &&
                                        ![
                                          'archived',
                                          'deleted',
                                        ].contains(r['status']))
                                      Text(
                                        t(
                                          'Previous approved version stays live',
                                          'النسخة المعتمدة السابقة تبقى منشورة',
                                          'وەشانی پەسەندکراوی پێشوو بەردەوامە',
                                        ),
                                        style: const TextStyle(fontSize: 10),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            PopupMenuButton<String>(
                              enabled: !busy,
                              onSelected: (v) {
                                if (v == 'preview') {
                                  Navigator.of(context)
                                      .push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              SellerProductPreview(product: r),
                                        ),
                                      )
                                      .then((_) {
                                        if (mounted) refresh();
                                      });
                                } else if (v == 'edit') {
                                  edit(r);
                                } else if (v == 'duplicate') {
                                  edit(r, true);
                                } else {
                                  action(v, [r['id']]);
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'preview',
                                  child: Text(
                                    t('Preview', 'معاينة', 'پێشبینین'),
                                  ),
                                ),
                                if (r['status'] != 'deleted')
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text(t('Edit', 'تعديل', 'دەستکاری')),
                                  ),
                                PopupMenuItem(
                                  value: 'duplicate',
                                  child: Text(
                                    t('Duplicate', 'نسخ', 'لەبەرگرتنەوە'),
                                  ),
                                ),
                                if ([
                                  'archived',
                                  'deleted',
                                ].contains(r['status']))
                                  PopupMenuItem(
                                    value: 'restore',
                                    child: Text(
                                      t(
                                        'Restore draft',
                                        'استعادة مسودة',
                                        'گەڕاندنەوەی ڕەشنووس',
                                      ),
                                    ),
                                  )
                                else
                                  PopupMenuItem(
                                    value: 'archive',
                                    child: Text(
                                      t('Archive', 'أرشفة', 'ئەرشیف'),
                                    ),
                                  ),
                                if (r['status'] != 'deleted')
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text(
                                      t(
                                        'Move to Trash',
                                        'نقل للمحذوفات',
                                        'گواستنەوە بۆ سەبەتە',
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
  String status(String s) => switch (s) {
    'all' => t('All', 'الكل', 'هەموو'),
    'draft' => t('Drafts', 'مسودات', 'ڕەشنووس'),
    'pending' => t('In review', 'قيد المراجعة', 'لە پێداچوونەوە'),
    'approved' => t('Approved', 'معتمد', 'پەسەندکراو'),
    'rejected' => t('Rejected', 'مرفوض', 'ڕەتکراو'),
    'archived' => t('Archived', 'مؤرشف', 'ئەرشیف'),
    'deleted' => t('Trash', 'المحذوفات', 'سەبەتە'),
    _ => s,
  };
}
