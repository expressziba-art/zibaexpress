import 'dart:convert';
import 'dart:async';

import 'package:flutter/foundation.dart';

import 'seller_pending_upload.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'seller_auth.dart';
import 'product_photo_studio.dart';
import 'seller_language.dart';
import 'photo_picker.dart' if (dart.library.html) 'photo_picker_web.dart';

class SellerProductEditor extends StatefulWidget {
  const SellerProductEditor({super.key, this.product, this.duplicate = false});
  final Map<String, dynamic>? product;
  final bool duplicate;
  @override
  State<SellerProductEditor> createState() => _SellerProductEditorState();
}

class _SellerProductEditorState extends State<SellerProductEditor> {
  final form = GlobalKey<FormState>();
  final fields = <String, TextEditingController>{};
  final options = <String>{};
  List<Map<String, dynamic>> media = [], variants = [];
  String? category, id, message;
  bool busy = false, dirty = false, submitting = false;
  SellerPendingUpload? pendingUpload;
  String? pendingStudioKey;
  int? editingMedia;
  late Future<List<Map<String, dynamic>>> categories;
  final draftStorage = SharedPreferencesAsync();
  Timer? draftTimer;
  String? savedDraft, lastDraftPayload;
  bool restoringDraft = false;
  late final draftKey =
      'seller.draft.${db.auth.currentUser!.id}.${widget.duplicate ? "copy-${widget.product?['id']}" : widget.product?['id'] ?? "new"}';
  Future<void> draftWrites = Future.value();
  Future<void> persistDraft() {
    if ((!dirty && pendingUpload == null) || restoringDraft) {
      return Future.value();
    }
    final payload = jsonEncode({
      'fields': {for (final e in fields.entries) e.key: e.value.text},
      'options': options.toList(),
      'category': category,
      'media': media,
      'variants': variants,
    });
    if (payload == lastDraftPayload) return draftWrites;
    lastDraftPayload = payload;
    draftWrites = draftWrites
        .then((_) => draftStorage.setString(draftKey, payload))
        .catchError((Object _) {
          if (lastDraftPayload == payload) lastDraftPayload = null;
        });
    return draftWrites;
  }

  Future<void> findDraft() async {
    try {
      final value = await draftStorage.getString(draftKey);
      if (mounted && value != null) setState(() => savedDraft = value);
    } catch (_) {
      /* Cloud save remains available. */
    }
  }

  void restoreDraft() {
    try {
      final data = jsonDecode(savedDraft!) as Map;
      restoringDraft = true;
      for (final e in (data['fields'] as Map).entries) {
        fields[e.key]?.text = e.value.toString();
      }
      setState(() {
        options
          ..clear()
          ..addAll(List<String>.from(data['options']));
        category = data['category'];
        media = List<Map<String, dynamic>>.from(data['media']);
        variants = List<Map<String, dynamic>>.from(data['variants']);
        savedDraft = null;
        dirty = true;
      });
    } catch (_) {
      if (mounted) setState(() => savedDraft = null);
    } finally {
      restoringDraft = false;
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
    final r = widget.product ?? {};
    final details = Map<String, dynamic>.from(r['details'] ?? {});
    id = widget.duplicate ? null : r['id'];
    category = r['category_id'];
    for (final key in [
      'name',
      'description',
      'price',
      'stock',
      'sale_price',
      'brand',
      'colour',
      'size',
      'sku',
      'expiry_date',
      'condition',
      'material',
      'weight',
      'dimensions',
      'barcode',
      'warranty',
    ]) {
      String val = '';
      if (['name', 'description', 'price', 'stock'].contains(key)) {
        val = '${r[key] ?? ''}';
      } else {
        val = '${details[key] ?? ''}';
      }
      fields[key] = TextEditingController(text: val);
      if (details[key] != null) options.add(key);
    }
    if (r['original_price'] != null) {
      options.add('sale');
      fields['price']!.text = '${r['original_price']}';
      fields['sale_price']!.text = '${r['price']}';
    }
    if (widget.duplicate) {
      fields['name']!.text = '${r['name']} (copy)';
      fields['sku']!.clear();
    }
    media = (jsonDecode(jsonEncode(r['media'] ?? [])) as List)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (media.isEmpty && r['photo_path'] != null) {
      media.add({'kind': 'image', 'path': r['photo_path']});
    }
    variants = (jsonDecode(jsonEncode(r['variants'] ?? [])) as List)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (variants.isNotEmpty) options.add('variants');
    for (final controller in fields.values) {
      controller.addListener(() => dirty = true);
    }
    categories = loadCategories();
    findDraft();
    draftTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      persistDraft();
    });
  }

  Future<List<Map<String, dynamic>>> loadCategories() async => db
      .from('categories')
      .select('id,name')
      .eq('active', true)
      .order('position');
  @override
  void dispose() {
    draftTimer?.cancel();
    persistDraft();
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<bool> leave() async =>
      (!dirty && pendingUpload == null) ||
      await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: Text(
                t(
                  'Discard unsaved changes?',
                  'تجاهل التغييرات غير المحفوظة؟',
                  'گۆڕانکاریی پاشەکەوتنەکراو بسڕێتەوە؟',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(
                    t('Keep editing', 'متابعة التعديل', 'بەردەوامبە'),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(t('Discard', 'تجاهل', 'وازهێنان')),
                ),
              ],
            ),
          ) ==
          true;
  void error(Object e) {
    setState(
      () => message = e is PostgrestException
          ? e.message
          : e is FormatException
          ? e.message
          : t(
              'Could not save. Check your connection and try again.',
              'تعذر الحفظ. تحقق من الاتصال وحاول مجدداً.',
              'نەتوانرا پاشەکەوت بکرێت. پەیوەندی بپشکنە و دووبارە بکەوە.',
            ),
    );
  }

  Future<void> upload(bool video, {bool camera = false}) async {
    if (busy || pendingUpload != null) return;
    if (media.where((m) => m['kind'] == (video ? 'video' : 'image')).length >=
        (video ? 3 : 12)) {
      setState(
        () => message = t(
          'Maximum 12 photos and 3 videos',
          'الحد الأقصى 12 صورة و3 فيديوهات',
          'زۆرترین ١٢ وێنە و ٣ ڤیدیۆ',
        ),
      );
      return;
    }
    setState(() => busy = true);
    try {
      var f = await chooseProductPhoto(video: video, camera: camera);
      if (f != null && !video && mounted) {
        pendingStudioKey =
            '$draftKey.studio.${DateTime.now().microsecondsSinceEpoch}';
        final original = f;
        f = await Navigator.of(context).push<ProductPhoto>(
          MaterialPageRoute(
            builder: (_) =>
                ProductPhotoStudio(photo: original, draftKey: pendingStudioKey),
          ),
        );
      }
      if (f == null) return;
      final ext = f.name.split('.').last.toLowerCase();
      final mime = switch (ext) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        'mp4' => 'video/mp4',
        'webm' => 'video/webm',
        _ => throw const FormatException('Unsupported file type'),
      };
      if (video != mime.startsWith('video/')) {
        throw const FormatException('Choose the correct media type');
      }
      if (f.bytes.length > (video ? 26214400 : 5242880)) {
        throw const FormatException(
          'Photos: 5 MB maximum. Videos: 25 MB maximum.',
        );
      }
      final path =
          '${db.auth.currentUser!.id}/${DateTime.now().microsecondsSinceEpoch}.${ext == 'jpeg' ? 'jpg' : ext}';
      pendingUpload = SellerPendingUpload(
        path: path,
        bytes: f.bytes,
        mime: mime,
        video: video,
      );
      await sendPendingUpload();
    } catch (e) {
      if (mounted) error(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> editPhoto(int index) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final path = media[index]['path'] as String;
      final bytes = await db.storage
          .from('seller-product-photos')
          .download(path);
      final studioKey =
          await draftStorage.getString('seller.studio.path.$path') ??
          '$draftKey.studio.${DateTime.now().microsecondsSinceEpoch}';
      await draftStorage.setString('seller.studio.path.$path', studioKey);
      if (!mounted) return;
      final result = await Navigator.of(context).push<ProductPhoto>(
        MaterialPageRoute(
          builder: (_) => ProductPhotoStudio(
            photo: ProductPhoto('product.png', bytes),
            draftKey: studioKey,
          ),
        ),
      );
      if (result == null) return;
      if (result.bytes.length > 5242880) {
        throw const FormatException('Photos: 5 MB maximum.');
      }
      pendingStudioKey = studioKey;
      editingMedia = index;
      pendingUpload = SellerPendingUpload(
        path:
            '${db.auth.currentUser!.id}/${DateTime.now().microsecondsSinceEpoch}.png',
        bytes: result.bytes,
        mime: 'image/png',
        video: false,
      );
      await sendPendingUpload();
    } catch (e) {
      if (mounted) error(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> sendPendingUpload() async {
    final upload = pendingUpload;
    if (upload == null || upload.sending) return;
    if (mounted) {
      setState(() {
        busy = true;
        message = null;
      });
    }
    final bucket = db.storage.from(
      upload.video ? 'seller-product-videos' : 'seller-product-photos',
    );
    try {
      final completed = await upload.send(
        upload: () async {
          await bucket.uploadBinary(
            upload.path,
            upload.bytes,
            fileOptions: FileOptions(contentType: upload.mime),
          );
        },
        alreadyStored: () async {
          try {
            return listEquals(await bucket.download(upload.path), upload.bytes);
          } catch (_) {
            return false;
          }
        },
      );
      if (mounted && completed) {
        setState(() {
          final item = <String, dynamic>{
            'kind': upload.video ? 'video' : 'image',
            'path': upload.path,
          };
          if (editingMedia != null) {
            media[editingMedia!] = item;
          } else {
            media.add(item);
          }
          editingMedia = null;
          pendingUpload = null;
          dirty = true;
          message = null;
        });
        if (pendingStudioKey != null) {
          await draftStorage.setString(
            'seller.studio.path.${upload.path}',
            pendingStudioKey!,
          );
          pendingStudioKey = null;
        }
        await persistDraft();
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = t(
            'Upload failed. Your file is kept here—tap Retry upload.',
            'فشل الرفع. ملفك محفوظ هنا—اضغط إعادة الرفع.',
            'بارکردن سەرنەکەوت. فایلەکەت لێرە ماوە—دووبارە باری بکە.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save(bool submit) async {
    if (busy) return;
    if (pendingUpload != null) {
      setState(
        () => message = t(
          'Retry or remove the unfinished upload first.',
          'أعد رفع الملف غير المكتمل أو أزله أولاً.',
          'سەرەتا فایلە تەواونەکراوەکە دووبارە بار بکە یان لایببە.',
        ),
      );
      return;
    }
    submitting = submit;
    if (!form.currentState!.validate()) return;
    if (submit &&
        (category == null ||
            fields['description']!.text.trim().length < 2 ||
            !media.any((m) => m['kind'] == 'image'))) {
      setState(
        () => message = t(
          'Add a category, description and at least one photo before submitting.',
          'أضف فئة ووصفاً وصورة واحدة على الأقل قبل الإرسال.',
          'پۆل، وەسف و لانیکەم یەک وێنە زیاد بکە پێش ناردن.',
        ),
      );
      return;
    }
    if (options.contains('variants') && variants.isEmpty) {
      setState(
        () => message = t(
          'Add at least one variant or turn variants off.',
          'أضف نوعاً واحداً أو عطّل الأنواع.',
          'لانیکەم یەک جۆر زیاد بکە یان جۆرەکان بکوژێنەوە.',
        ),
      );
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final base = int.tryParse(fields['price']!.text) ?? 1;
      final price = options.contains('sale') && !options.contains('variants')
          ? int.parse(fields['sale_price']!.text)
          : base;
      final details = <String, dynamic>{
        for (final key in options)
          if (fields.containsKey(key) && fields[key]!.text.trim().isNotEmpty)
            key: fields[key]!.text.trim(),
      };
      final data = {
        'name': fields['name']!.text.trim(),
        'description': fields['description']!.text.trim(),
        'category_id': category,
        'price': price,
        'original_price':
            options.contains('sale') && !options.contains('variants')
            ? base
            : null,
        'stock': int.tryParse(fields['stock']!.text) ?? 0,
        'details': details,
        'media': media,
        'variants': options.contains('variants') ? variants : [],
      };
      final saved = await db.rpc(
        'seller_save_product',
        params: {'p_id': id, 'p_data': data, 'p_submit': submit},
      );
      if (!mounted) return;
      id = saved as String;
      setState(() => dirty = false);
      draftTimer?.cancel();
      await draftWrites;
      try {
        await draftStorage.remove(draftKey);
      } catch (_) {
        /* Product is already saved on the server. */
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            submit
                ? t(
                    'Submitted for review',
                    'أُرسل للمراجعة',
                    'نێردرا بۆ پێداچوونەوە',
                  )
                : t('Product saved', 'تم حفظ المنتج', 'کاڵا پاشەکەوت کرا'),
          ),
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    } catch (e) {
      if (mounted) error(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget input(
    String key,
    String label, {
    bool required = false,
    bool numeric = false,
    int max = 120,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: fields[key],
      enabled: !busy,
      maxLines: lines,
      maxLength: numeric ? null : max,
      keyboardType: numeric ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      validator: (v) {
        final text = v?.trim() ?? '';
        if (required && text.length < 2 && !numeric) {
          return t(
            'Enter at least 2 characters',
            'أدخل حرفين على الأقل',
            'لانیکەم دوو پیت بنووسە',
          );
        }
        if (numeric && text.isNotEmpty) {
          final n = int.tryParse(text);
          if (n == null ||
              n < (key == 'stock' ? 0 : 1) ||
              n > (key == 'stock' ? 1000000 : 1000000000)) {
            return t(
              'Enter a valid whole number',
              'أدخل عدداً صحيحاً صالحاً',
              'ژمارەی تەواوی دروست بنووسە',
            );
          }
          if (key == 'sale_price' &&
              n >= (int.tryParse(fields['price']!.text) ?? 0)) {
            return t(
              'Must be below regular price',
              'يجب أن يكون أقل من السعر الأصلي',
              'دەبێت کەمتر بێت لە نرخی بنەڕەت',
            );
          }
        }
        if (required && text.isEmpty) return t('Required', 'مطلوب', 'پێویستە');
        return null;
      },
    ),
  );
  Widget section(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    ),
  );
  Widget optional(String key, String label, {Widget? child}) => Column(
    children: [
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: options.contains(key),
        onChanged: busy
            ? null
            : (v) => setState(() {
                v ? options.add(key) : options.remove(key);
                dirty = true;
              }),
      ),
      if (options.contains(key)) child ?? input(key, label),
    ],
  );
  Future<void> variant([int? index]) async {
    final old = index == null ? <String, dynamic>{} : variants[index];
    final attrs = old['attributes'] as Map? ?? {};
    final controls = {
      for (final k in [
        'sku',
        'colour',
        'size',
        'price',
        'original_price',
        'stock',
      ])
        k: TextEditingController(
          text:
              '${['colour', 'size'].contains(k) ? attrs[k] ?? '' : old[k] ?? ''}',
        ),
    };
    final key = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('Product variant', 'نوع المنتج', 'جۆری کاڵا')),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Form(
              key: key,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final entry in [
                    ('sku', 'SKU'),
                    (
                      'colour',
                      t(
                        'Colour (optional)',
                        'اللون (اختياري)',
                        'ڕەنگ (ئارەزوومەندانە)',
                      ),
                    ),
                    (
                      'size',
                      t(
                        'Size (optional)',
                        'الحجم (اختياري)',
                        'قەبارە (ئارەزوومەندانە)',
                      ),
                    ),
                    (
                      'price',
                      t(
                        'Selling price (IQD)',
                        'سعر البيع (د.ع)',
                        'نرخی فرۆشتن',
                      ),
                    ),
                    (
                      'original_price',
                      t(
                        'Earlier price (optional)',
                        'السعر السابق (اختياري)',
                        'نرخی پێشوو (ئارەزوومەندانە)',
                      ),
                    ),
                    ('stock', t('Stock', 'المخزون', 'کۆگا')),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TextFormField(
                        controller: controls[entry.$1],
                        decoration: InputDecoration(labelText: entry.$2),
                        keyboardType:
                            [
                              'price',
                              'stock',
                              'original_price',
                            ].contains(entry.$1)
                            ? TextInputType.number
                            : TextInputType.text,
                        validator: (v) {
                          final x = v?.trim() ?? '';
                          if (entry.$1 == 'sku') {
                            if (x.isEmpty ||
                                x.length > 60 ||
                                variants.asMap().entries.any(
                                  (e) => e.key != index && e.value['sku'] == x,
                                )) {
                              return t(
                                'Enter a unique SKU',
                                'أدخل SKU فريداً',
                                'SKUی تایبەت بنووسە',
                              );
                            }
                          }
                          if ([
                            'price',
                            'stock',
                            'original_price',
                          ].contains(entry.$1)) {
                            if (entry.$1 == 'original_price' && x.isEmpty) {
                              return null;
                            }
                            final n = int.tryParse(x);
                            if (n == null ||
                                n < (entry.$1 == 'stock' ? 0 : 1) ||
                                n >
                                    (entry.$1 == 'stock'
                                        ? 1000000
                                        : 1000000000)) {
                              return t(
                                'Invalid number',
                                'عدد غير صالح',
                                'ژمارە نادروستە',
                              );
                            }
                            if (entry.$1 == 'original_price' &&
                                n <=
                                    (int.tryParse(controls['price']!.text) ??
                                        0)) {
                              return t(
                                'Must exceed selling price',
                                'يجب أن يزيد عن سعر البيع',
                                'دەبێت زیاتر بێت لە نرخی فرۆشتن',
                              );
                            }
                          }
                          return null;
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t('Cancel', 'إلغاء', 'پاشگەزبوونەوە')),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) Navigator.pop(c, true);
            },
            child: Text(t('Save variant', 'حفظ النوع', 'پاشەکەوتی جۆر')),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      final row = {
        'sku': controls['sku']!.text.trim(),
        'price': int.parse(controls['price']!.text),
        'stock': int.parse(controls['stock']!.text),
        'original_price': int.tryParse(controls['original_price']!.text),
        'attributes': {
          for (final k in ['colour', 'size'])
            if (controls[k]!.text.trim().isNotEmpty)
              k: controls[k]!.text.trim(),
        },
      };
      setState(() {
        if (index == null) {
          variants.add(row);
        } else {
          variants[index] = row;
        }
        dirty = true;
      });
    }
    for (final c in controls.values) {
      c.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy && !dirty && pendingUpload == null,
    onPopInvokedWithResult: (didPop, _) async {
      if (!didPop && !busy && await leave() && context.mounted) {
        setState(() => dirty = false);
        draftTimer?.cancel();
        await draftWrites;
        try {
          await draftStorage.remove(draftKey);
        } catch (_) {}
        if (context.mounted) Navigator.pop(context);
      }
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          id == null
              ? t('New product', 'منتج جديد', 'کاڵای نوێ')
              : t('Edit product', 'تعديل المنتج', 'دەستکاریی کاڵا'),
        ),
      ),
      body: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (pendingUpload != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        t('Media upload', 'رفع الوسائط', 'بارکردنی فایل'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (busy) const LinearProgressIndicator(),
                      if (!busy)
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: sendPendingUpload,
                              icon: const Icon(Icons.refresh),
                              label: Text(
                                t(
                                  'Retry upload',
                                  'إعادة الرفع',
                                  'دووبارە بارکردن',
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => setState(() {
                                pendingUpload = null;
                                message = null;
                              }),
                              child: Text(t('Remove', 'إزالة', 'لابردن')),
                            ),
                          ],
                        ),
                      Text(
                        t(
                          'Keep this editor open until the upload finishes.',
                          'أبقِ المحرر مفتوحاً حتى يكتمل الرفع.',
                          'دەستکاریکەرەکە کراوە بهێڵەوە تا بارکردن تەواو دەبێت.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (savedDraft != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.restore),
                  title: Text(
                    t(
                      'Unfinished draft on this device',
                      'مسودة غير مكتملة على هذا الجهاز',
                      'ڕەشنووسێکی تەواونەکراو لەم ئامێرە',
                    ),
                  ),
                  trailing: TextButton(
                    onPressed: busy ? null : restoreDraft,
                    child: Text(t('Restore', 'استعادة', 'گەڕاندنەوە')),
                  ),
                ),
              ),
            section(
              t(
                '1 · Photos & videos',
                '1 · الصور والفيديو',
                '١ · وێنە و ڤیدیۆ',
              ),
              [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: busy
                          ? null
                          : () => upload(false, camera: true),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(t('Camera', 'الكاميرا', 'کامێرا')),
                    ),
                    OutlinedButton.icon(
                      onPressed: busy ? null : () => upload(false),
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: Text(t('Photos', 'الصور', 'وێنەکان')),
                    ),
                    OutlinedButton.icon(
                      onPressed: busy ? null : () => upload(true),
                      icon: const Icon(Icons.video_library_outlined),
                      label: Text(t('Video', 'فيديو', 'ڤیدیۆ')),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  t(
                    'First photo is the cover. Up to 12 photos (5 MB each) and 3 videos (25 MB each). Upload files one at a time.',
                    'الصورة الأولى هي الغلاف. حتى 12 صورة (5 MB) و3 فيديوهات (25 MB). ارفع الملفات واحداً تلو الآخر.',
                    'یەکەم وێنە بەرگە. تا ١٢ وێنە (٥ MB) و ٣ ڤیدیۆ (٢٥ MB). تاک تاک بار بکە.',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (i, m) in media.indexed)
                      SizedBox(
                        width: 100,
                        child: Column(
                          children: [
                            if (m['kind'] == 'image')
                              Image.network(
                                db.storage
                                    .from('seller-product-photos')
                                    .getPublicUrl(m['path']),
                                height: 80,
                                width: 100,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox(height: 80),
                              )
                            else
                              Container(
                                height: 80,
                                alignment: Alignment.center,
                                child: const Text('▶ VIDEO'),
                              ),
                            if (m['kind'] == 'image')
                              TextButton.icon(
                                onPressed: busy ? null : () => editPhoto(i),
                                icon: const Icon(Icons.edit, size: 16),
                                label: Text(t('Edit', 'تعديل', 'دەستکاری')),
                              ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (m['kind'] == 'image')
                                  IconButton(
                                    tooltip: t(
                                      'Make cover',
                                      'تعيين غلاف',
                                      'بیکە بە بەرگ',
                                    ),
                                    onPressed: busy
                                        ? null
                                        : () => setState(() {
                                            media.removeAt(i);
                                            media.insert(0, m);
                                            dirty = true;
                                          }),
                                    icon: const Icon(
                                      Icons.star_outline,
                                      size: 18,
                                    ),
                                  ),
                                IconButton(
                                  tooltip: t('Remove', 'إزالة', 'لابردن'),
                                  onPressed: busy
                                      ? null
                                      : () => setState(() {
                                          media.removeAt(i);
                                          dirty = true;
                                        }),
                                  icon: const Icon(Icons.close, size: 18),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                if (busy) const LinearProgressIndicator(),
              ],
            ),
            if (widget.product?['product_id'] != null && !widget.duplicate)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  t(
                    'Existing variant stock is managed in Inventory & warehouses. Product approval will not reset live quantities.',
                    'مخزون الأصناف الحالية يدار من المخزون والمخازن. الموافقة لا تعيد تعيين الكميات.',
                    'کۆگای جۆرە هەبووەکان لە کۆگا بەڕێوەدەبرێت. پەسەندکردن ژمارەکان ناگۆڕێت.',
                  ),
                ),
              ),
            Text(
              t(
                'Save your progress as a draft. Submit when ready for ZibaExpress review.',
                'احفظ تقدمك كمسودة وأرسله لمراجعة ZibaExpress عندما يكون جاهزاً.',
                'وەک ڕەشنووس پاشەکەوت بکە و کاتێک ئامادە بوو بۆ پێداچوونەوە بنێرە.',
              ),
            ),
            const SizedBox(height: 12),
            section(
              t(
                '2 · Product basics',
                '2 · معلومات المنتج',
                '٢ · زانیاریی کاڵا',
              ),
              [
                input(
                  'name',
                  t('Product name *', 'اسم المنتج *', 'ناوی کاڵا *'),
                  required: true,
                ),
                input(
                  'description',
                  t('Description', 'الوصف', 'وەسف'),
                  max: 2000,
                  lines: 4,
                ),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: categories,
                  builder: (c, s) {
                    if (s.hasError) {
                      return TextButton(
                        onPressed: () => setState(() {
                          categories = loadCategories();
                        }),
                        child: Text(
                          t(
                            'Retry categories',
                            'إعادة تحميل الفئات',
                            'بارکردنەوەی پۆلەکان',
                          ),
                        ),
                      );
                    }
                    if (!s.hasData) return const LinearProgressIndicator();
                    return DropdownButtonFormField<String>(
                      initialValue: s.data!.any((r) => r['id'] == category)
                          ? category
                          : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: t('Category', 'الفئة', 'پۆل'),
                      ),
                      items: s.data!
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
                      onChanged: busy
                          ? null
                          : (v) => setState(() {
                              category = v;
                              dirty = true;
                            }),
                    );
                  },
                ),
              ],
            ),
            section(
              t(
                '3 · Pricing & inventory',
                '3 · الأسعار والمخزون',
                '٣ · نرخ و کۆگا',
              ),
              [
                if (!options.contains('variants')) ...[
                  input(
                    'price',
                    t(
                      'Regular selling price (IQD) *',
                      'سعر البيع الأصلي (د.ع) *',
                      'نرخی بنەڕەتی فرۆشتن *',
                    ),
                    numeric: true,
                    required: true,
                  ),
                  optional(
                    'sale',
                    t('Sale price', 'سعر التخفيض', 'نرخی داشکاندن'),
                    child: input(
                      'sale_price',
                      t(
                        'Discounted selling price (IQD)',
                        'سعر البيع المخفّض (د.ع)',
                        'نرخی فرۆشتنی داشکاو',
                      ),
                      numeric: true,
                      required: true,
                    ),
                  ),
                  input(
                    'stock',
                    t(
                      'Available stock *',
                      'المخزون المتاح *',
                      'کۆگای بەردەست *',
                    ),
                    numeric: true,
                    required: true,
                  ),
                ],
                optional(
                  'variants',
                  t('Product variants', 'أنواع المنتج', 'جۆرەکانی کاڵا'),
                  child: Column(
                    children: [
                      Text(
                        t(
                          'Each variant has its own SKU, price and stock.',
                          'لكل نوع SKU وسعر ومخزون خاص.',
                          'هەر جۆرە SKU و نرخ و کۆگای خۆی هەیە.',
                        ),
                      ),
                      for (final (i, v) in variants.indexed)
                        ListTile(
                          title: Text(
                            '${v['sku']} · ${v['attributes'].values.join(' / ')}',
                          ),
                          subtitle: Text('${v['price']} IQD · ${v['stock']}'),
                          onTap: busy ? null : () => variant(i),
                          trailing: IconButton(
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    variants.removeAt(i);
                                    dirty = true;
                                  }),
                            icon: const Icon(Icons.close),
                          ),
                        ),
                      OutlinedButton(
                        onPressed: busy || variants.length >= 100
                            ? null
                            : () => variant(),
                        child: Text(
                          t('+ Add variant', '+ إضافة نوع', '+ زیادکردنی جۆر'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            section(
              t(
                '4 · Optional details',
                '4 · تفاصيل اختيارية',
                '٤ · وردەکاریی ئارەزوومەندانە',
              ),
              [
                for (final entry in [
                  ('brand', t('Brand', 'العلامة التجارية', 'براند')),
                  ('colour', t('Colour', 'اللون', 'ڕەنگ')),
                  ('size', t('Size', 'الحجم', 'قەبارە')),
                  ('sku', 'SKU'),
                  (
                    'condition',
                    t(
                      'Condition (new / used)',
                      'الحالة (جديد / مستعمل)',
                      'دۆخ (نوێ / بەکارهاتوو)',
                    ),
                  ),
                  ('material', t('Material', 'المادة', 'ماددە')),
                  (
                    'weight',
                    t(
                      'Weight (include unit)',
                      'الوزن (مع الوحدة)',
                      'کێش (لەگەڵ یەکە)',
                    ),
                  ),
                  (
                    'dimensions',
                    t(
                      'Dimensions (include unit)',
                      'الأبعاد (مع الوحدة)',
                      'ڕەهەند (لەگەڵ یەکە)',
                    ),
                  ),
                  ('barcode', t('Barcode', 'الباركود', 'بارکۆد')),
                  (
                    'warranty',
                    t('Warranty details', 'تفاصيل الضمان', 'وردەکاریی گەرەنتی'),
                  ),
                ])
                  optional(entry.$1, entry.$2),
                optional(
                  'expiry_date',
                  t('Expiry date', 'تاريخ الانتهاء', 'بەرواری بەسەرچوون'),
                  child: TextFormField(
                    controller: fields['expiry_date'],
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: t(
                        'Choose date',
                        'اختر التاريخ',
                        'بەروار هەڵبژێرە',
                      ),
                    ),
                    onTap: busy
                        ? null
                        : () async {
                            final now = DateTime.now();
                            final date = await showDatePicker(
                              context: context,
                              firstDate: now,
                              lastDate: DateTime(now.year + 20),
                            );
                            if (date != null) {
                              fields['expiry_date']!.text = date
                                  .toIso8601String()
                                  .substring(0, 10);
                            }
                          },
                  ),
                ),
              ],
            ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  message!,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: busy ? null : () => save(false),
                  child: Text(
                    t('Save draft', 'حفظ مسودة', 'پاشەکەوتی ڕەشنووس'),
                  ),
                ),
                FilledButton(
                  onPressed: busy ? null : () => save(true),
                  child: Text(
                    t(
                      'Submit for review',
                      'إرسال للمراجعة',
                      'ناردن بۆ پێداچوونەوە',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    ),
  );
}
