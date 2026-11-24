import 'photo_picker.dart' if (dart.library.html) 'photo_picker_web.dart';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';

import 'seller_auth.dart';
import 'seller_language.dart';

String shopText(BuildContext context, String en, String ar, String ku) =>
    switch (SellerLanguage.of(context).code) {
      'ar' => ar,
      'ckb' => ku,
      _ => en,
    };

class ShopProfileEditor extends StatefulWidget {
  const ShopProfileEditor({super.key, required this.store});
  final Map<String, dynamic> store;
  @override
  State<ShopProfileEditor> createState() => _ShopProfileEditorState();
}

class _ShopProfileEditorState extends State<ShopProfileEditor> {
  late final about = TextEditingController(
    text: widget.store['shop_description'] as String? ?? '',
  );
  late final banner = TextEditingController(
    text: widget.store['shop_banner_url'] as String? ?? '',
  );
  late final pickup = TextEditingController(
    text: widget.store['pickup_address'] as String? ?? '',
  );
  late final hours = TextEditingController(
    text: widget.store['opening_hours'] as String? ?? '',
  );
  late final logo = TextEditingController(
    text: widget.store['shop_logo_url'] as String? ?? '',
  );
  late bool holiday = widget.store['holiday_mode'] == true;
  final form = GlobalKey<FormState>();
  bool saving = false;
  @override
  void dispose() {
    pickup.dispose();
    hours.dispose();
    logo.dispose();
    about.dispose();
    banner.dispose();
    super.dispose();
  }

  Future<void> uploadLogo() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final photo = await chooseProductPhoto();
      if (photo == null) return;
      final ext = photo.name.split('.').last.toLowerCase();
      final mime = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
      }[ext];
      if (mime == null || photo.bytes.length > 5242880) {
        throw const FormatException('Choose a JPG, PNG or WebP under 5 MB');
      }
      final bucket = db.storage.from('seller-product-photos');
      final path =
          '${db.auth.currentUser!.id}/logo-${DateTime.now().microsecondsSinceEpoch}.$ext';
      await bucket
          .uploadBinary(
            path,
            photo.bytes,
            fileOptions: FileOptions(contentType: mime),
          )
          .timeout(const Duration(seconds: 45));
      if (mounted) setState(() => logo.text = bucket.getPublicUrl(path));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              shopText(
                context,
                'Could not upload logo. Choose JPG, PNG or WebP under 5 MB and retry.',
                'تعذر رفع الشعار. اختر صورة أقل من 5 ميغابايت وحاول مجدداً.',
                'نەتوانرا لۆگۆ بار بکرێت. وێنەی کەمتر لە ٥ مێگابایت هەڵبژێرە.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() => saving = true);
    try {
      await db
          .rpc(
            'save_seller_store_settings',
            params: {
              'p_description': about.text.trim(),
              'p_banner_url': banner.text.trim(),
              'p_logo_url': logo.text.trim(),
              'p_pickup_address': pickup.text.trim(),
              'p_opening_hours': hours.text.trim(),
              'p_holiday': holiday,
            },
          )
          .timeout(const Duration(seconds: 25));
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              shopText(
                context,
                'Could not save. Please retry.',
                'تعذر الحفظ، حاول مجدداً',
                'پاشەکەوت نەکرا، دووبارە هەوڵ بدەوە',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.store['store_name'] as String)),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextFormField(
            controller: about,
            maxLength: 1200,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: shopText(
                context,
                'Public shop description',
                'وصف المتجر العام',
                'وەسفی فرۆشگای گشتی',
              ),
            ),
          ),
          TextFormField(
            controller: banner,
            maxLength: 2048,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: shopText(
                context,
                'Banner image URL (optional)',
                'رابط صورة الغلاف (اختياري)',
                'بەستەری وێنەی بانەر (ئارەزوومەندانە)',
              ),
            ),
            validator: (v) {
              final text = v?.trim() ?? '', uri = Uri.tryParse(text);
              return text.isEmpty ||
                      (uri?.scheme == 'https' && uri!.host.isNotEmpty)
                  ? null
                  : shopText(
                      context,
                      'Enter an HTTPS image link',
                      'أدخل رابط صورة HTTPS',
                      'بەستەری HTTPSی وێنە بنووسە',
                    );
            },
          ),
          OutlinedButton.icon(
            onPressed: saving ? null : uploadLogo,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: Text(
              shopText(
                context,
                'Upload store logo',
                'رفع شعار المتجر',
                'بارکردنی لۆگۆ',
              ),
            ),
          ),
          TextFormField(
            controller: logo,
            maxLength: 2048,
            decoration: InputDecoration(
              labelText: shopText(
                context,
                'Store logo URL',
                'رابط شعار المتجر',
                'بەستەری لۆگۆی فرۆشگا',
              ),
            ),
            validator: (v) =>
                (v == null ||
                    v.trim().isEmpty ||
                    (Uri.tryParse(v.trim())?.scheme == 'https' &&
                        Uri.tryParse(v.trim())!.host.isNotEmpty))
                ? null
                : 'Enter an HTTPS image link',
          ),
          TextFormField(
            controller: pickup,
            maxLength: 500,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: shopText(
                context,
                'Pickup address (private)',
                'عنوان الاستلام (خاص)',
                'ناونیشانی وەرگرتن (تایبەت)',
              ),
            ),
          ),
          TextFormField(
            controller: hours,
            maxLength: 500,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: shopText(
                context,
                'Opening hours · Iraq time',
                'ساعات العمل · توقيت العراق',
                'کاتەکانی کار · کاتی عێراق',
              ),
            ),
          ),
          SwitchListTile(
            value: holiday,
            onChanged: saving ? null : (v) => setState(() => holiday = v),
            title: Text(
              shopText(context, 'Holiday mode', 'وضع العطلة', 'دۆخی پشوو'),
            ),
            subtitle: Text(
              shopText(
                context,
                'Pause new purchases. Existing orders still need fulfilment.',
                'إيقاف الطلبات الجديدة. يجب إكمال الطلبات الحالية.',
                'کڕینی نوێ ڕابگرە. داواکارییە کۆنەکان تەواو بکە.',
              ),
            ),
          ),
          FilledButton(
            onPressed: saving ? null : save,
            child: saving
                ? const CircularProgressIndicator()
                : Text(shopText(context, 'Save', 'حفظ', 'پاشەکەوتکردن')),
          ),
        ],
      ),
    ),
  );
}
