import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SellerLanguage extends InheritedWidget {
  const SellerLanguage(
    this.code,
    this.appearance,
    this.setLanguage,
    this.setAppearance, {
    required super.child,
    super.key,
  });
  final String code;
  final int appearance;
  final ValueChanged<String> setLanguage;
  final ValueChanged<int> setAppearance;

  static SellerLanguage of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SellerLanguage>()!;

  static String translate(BuildContext context, String text) {
    final code = context
        .dependOnInheritedWidgetOfExactType<SellerLanguage>()
        ?.code;
    final translations = _words[text];
    return switch (code) {
      'ar' => translations?.$1 ?? text,
      'ckb' => translations?.$2 ?? text,
      _ => text,
    };
  }

  @override
  bool updateShouldNotify(SellerLanguage oldWidget) =>
      code != oldWidget.code || appearance != oldWidget.appearance;
}

class SellerText extends Text {
  const SellerText(super.data, {super.key, super.style, super.maxLines, super.overflow});

  @override
  Widget build(BuildContext context) => Text(
    SellerLanguage.translate(context, data!),
    style: style,
    maxLines: maxLines,
    overflow: overflow,
  );
}

class SellerLanguageGate extends StatefulWidget {
  const SellerLanguageGate({required this.child, super.key});
  final Widget child;

  @override
  State<SellerLanguageGate> createState() => _SellerLanguageGateState();
}

class _SellerLanguageGateState extends State<SellerLanguageGate> {
  final preferences = SharedPreferencesAsync();
  String? code;
  int appearance = 0;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    try {
      final saved = await preferences
          .getString('seller.language')
          .timeout(const Duration(seconds: 3));
      final savedAppearance = await preferences
          .getInt('seller.appearance')
          .timeout(const Duration(seconds: 3));
      if (savedAppearance != null &&
          savedAppearance >= 0 &&
          savedAppearance < sellerPalettes.length) {
        appearance = savedAppearance;
      }
      if (mounted && ['en', 'ar', 'ckb'].contains(saved)) code = saved;
    } catch (_) {
      // The app can still be used if device preferences are unavailable.
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final selected = code ?? 'en';
    {
      return SellerLanguage(
        selected,
        appearance,
        (value) {
          setState(() => code = value);
          preferences.setString("seller.language", value).ignore();
        },
        (value) {
          setState(() => appearance = value);
          preferences.setInt("seller.appearance", value).ignore();
        },
        child: Directionality(
          textDirection: selected == 'en'
              ? TextDirection.ltr
              : TextDirection.rtl,
          child: Theme(
            data: Theme.of(context).copyWith(
              visualDensity: VisualDensity.standard,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              cardTheme: CardThemeData(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                margin: const EdgeInsets.symmetric(vertical: 4),
              ),
              filledButtonTheme: FilledButtonThemeData(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              outlinedButtonTheme: OutlinedButtonThemeData(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              inputDecorationTheme: InputDecorationTheme(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
              ),
              colorScheme: ColorScheme.fromSeed(
                seedColor: sellerPalettes[appearance].$2,
              ),
              scaffoldBackgroundColor: sellerPalettes[appearance].$3,
            ),
            child: widget.child,
          ),
        ),
      );
    }
  }
}

const sellerPalettes = [
  ('Purple', Color(0xff5420b9), Color(0xffe7def5)),
  ('Blue', Color(0xff174594), Color(0xffe3edfa)),
  ('Teal', Color(0xff065f58), Color(0xffdeefeb)),
  ('Rose', Color(0xff8e2052), Color(0xfff6e1ea)),
  ('Midnight', Color(0xff222d42), Color(0xffe4e8ef)),
  ('Dark Olive', Color(0xff333d24), Color(0xffe8ebdd)),
  ('Pink Panther', Color(0xffbb326d), Color(0xffffe3ef)),
];

const _words = <String, (String, String)>{
  "Could not start the seller app. Check your connection and try again.": (
    "تعذر بدء تطبيق البائع. تحقق من الاتصال وحاول مجدداً.",
    "نەتوانرا ئەپی فرۆشیار بکرێتەوە. پەیوەندییەکەت بپشکنە و دووبارە هەوڵ بدە.",
  ),
  "Forgot password?": ("نسيت كلمة المرور؟", "وشەی نهێنیت لەبیر کردووە؟"),
  "Resend confirmation email": (
    "إعادة إرسال رسالة التأكيد",
    "دووبارە ناردنەوەی ئیمەیڵی پشتڕاستکردنەوە",
  ),
  "Wait a minute before requesting another email.": (
    "انتظر دقيقة قبل طلب رسالة أخرى.",
    "یەک خولەک چاوەڕێ بکە پێش داواکردنی ئیمەیڵێکی تر.",
  ),
  "If your account is eligible, an email has been sent. Open the link on this device.":
      (
        "إذا كان حسابك مؤهلاً، فقد أُرسلت رسالة. افتح الرابط على هذا الجهاز.",
        "ئەگەر هەژمارەکەت شیاو بێت، ئیمەیڵ نێردراوە. بەستەرەکە لەم ئامێرە بکەرەوە.",
      ),
  "Could not send the email. Please wait a minute and try again.": (
    "تعذر إرسال الرسالة. انتظر دقيقة وحاول مجدداً.",
    "نەتوانرا ئیمەیڵ بنێردرێت. یەک خولەک چاوەڕێ بکە و دووبارە هەوڵ بدە.",
  ),
  "The connection timed out. Check your connection and try again.": (
    "انتهت مهلة الاتصال. تحقق من اتصالك وحاول مجدداً.",
    "کاتی پەیوەندی تەواو بوو. پەیوەندییەکەت بپشکنە و دووبارە هەوڵ بدە.",
  ),
  "Choose a new password": (
    "اختر كلمة مرور جديدة",
    "وشەیەکی نهێنی نوێ هەڵبژێرە",
  ),
  "New password": ("كلمة المرور الجديدة", "وشەی نهێنی نوێ"),
  "Confirm password": ("تأكيد كلمة المرور", "پشتڕاستکردنەوەی وشەی نهێنی"),
  "Use at least 8 characters": (
    "استخدم 8 أحرف على الأقل",
    "لانی کەم ٨ پیت بەکاربهێنە",
  ),
  "Passwords do not match": (
    "كلمتا المرور غير متطابقتين",
    "وشە نهێنییەکان یەک ناگرنەوە",
  ),
  "Save password": ("حفظ كلمة المرور", "پاشەکەوتکردنی وشەی نهێنی"),
  "Password updated": ("تم تحديث كلمة المرور", "وشەی نهێنی نوێ کرایەوە"),
  "Could not save your password. Try again.": (
    "تعذر حفظ كلمة المرور. حاول مجدداً.",
    "نەتوانرا وشەی نهێنی پاشەکەوت بکرێت. دووبارە هەوڵ بدە.",
  ),
  "Balance unavailable. Tap retry.": (
    "الرصيد غير متاح. اضغط لإعادة المحاولة.",
    "باڵانس بەردەست نییە. دووبارە هەوڵ بدە.",
  ),
  "New order": ("طلب جديد", "داواکاری نوێ"),
  "Order updated": ("تم تحديث الطلب", "داواکاری نوێ کرایەوە"),
  "Product approved": ("تمت الموافقة على المنتج", "کاڵا پەسەند کرا"),
  "Product needs changes": (
    "المنتج يحتاج إلى تعديلات",
    "کاڵا پێویستی بە گۆڕانکاری هەیە",
  ),
  "New product question": ("سؤال جديد عن منتج", "پرسیارێکی نوێ دەربارەی کاڵا"),
  "Could not load notifications.": (
    "تعذر تحميل الإشعارات.",
    "نەتوانرا ئاگادارکردنەوەکان بار بکرێن.",
  ),
  "Could not open this update. Please try again.": (
    "تعذر فتح هذا التحديث. حاول مجدداً.",
    "نەتوانرا ئەم نوێکردنەوەیە بکرێتەوە. دووبارە هەوڵ بدە.",
  ),
  "You are all caught up": (
    "لا توجد إشعارات جديدة",
    "هیچ ئاگادارکردنەوەیەکی نوێ نییە",
  ),

  'Settings': ('الإعدادات', 'ڕێکخستنەکان'),
  'Profile': ('الملف الشخصي', 'پرۆفایل'),
  'Appearance': ('المظهر', 'ڕووکار'),
  'Language': ('اللغة', 'زمان'),
  'Purple': ('بنفسجي', 'مۆر'),
  'Blue': ('أزرق', 'شین'),
  'Teal': ('أخضر مزرق', 'سەوزی شینباو'),
  'Rose': ('وردي', 'گوڵابی'),
  'Midnight': ('منتصف الليل', 'نیوەشەو'),
  'Dark Olive': ('زيتوني داكن', 'زەیتوونی تۆخ'),
  'Pink Panther': ('النمر الوردي', 'پڵنگی پەمەیی'),
  'Home': ('الرئيسية', 'سەرەکی'),
  'Store': ('المتجر', 'فرۆشگا'),
  'Products': ('المنتجات', 'بەرهەمەکان'),
  'Add product': ('إضافة منتج', 'زیادکردنی بەرهەم'),
  'Listing activity': ('نشاط المنتجات', 'چالاکی بەرهەمەکان'),
  'Recently added': ('أضيفت مؤخراً', 'تازە زیادکراون'),
  'Quick actions': ('إجراءات سريعة', 'کردارە خێراکان'),
  'Pending': ('قيد المراجعة', 'لە ژێر پێداچوونەوە'),
  'Approved': ('مقبول', 'پەسەندکراو'),
  'Rejected': ('مرفوض', 'ڕەتکراوە'),
  'Store information': ('معلومات المتجر', 'زانیاری فرۆشگا'),
  'Pickup city': ('مدينة الاستلام', 'شاری وەرگرتن'),
  'Contact phone': ('هاتف التواصل', 'ژمارەی پەیوەندی'),
  'Refresh store information': (
    'تحديث معلومات المتجر',
    'نوێکردنەوەی زانیاری فرۆشگا',
  ),
  'Open your store': ('افتح متجرك', 'فرۆشگاکەت بکەرەوە'),
  'Sign in or create an account': (
    'سجّل الدخول أو أنشئ حساباً',
    'بچۆ ژوورەوە یان هەژمار دروست بکە',
  ),
  'Sign in': ('تسجيل الدخول', 'چوونە ژوورەوە'),
  'Create account': ('إنشاء حساب', 'دروستکردنی هەژمار'),
  'Create seller account': ('إنشاء حساب بائع', 'دروستکردنی هەژماری فرۆشیار'),
  'Seller sign in': ('تسجيل دخول البائع', 'چوونە ژوورەوەی فرۆشیار'),
  'Create an account': ('إنشاء حساب', 'دروستکردنی هەژمار'),
  'Back to sign in': ('العودة لتسجيل الدخول', 'گەڕانەوە بۆ چوونە ژوورەوە'),
  'Email': ('البريد الإلكتروني', 'ئیمەیڵ'),
  'Password': ('كلمة المرور', 'تێپەڕەوشە'),
  'Store name': ('اسم المتجر', 'ناوی فرۆشگا'),
  'Contact name': ('اسم جهة الاتصال', 'ناوی کەسی پەیوەندی'),
  'Phone number': ('رقم الهاتف', 'ژمارەی تەلەفۆن'),
  'Category': ('الفئة', 'پۆل'),
  'Product name': ('اسم المنتج', 'ناوی بەرهەم'),
  'Description': ('الوصف', 'وەسف'),
  'Submit for review': ('إرسال للمراجعة', 'ناردن بۆ پێداچوونەوە'),
  'No products submitted yet.': (
    'لم تُرسل منتجات بعد.',
    'هێشتا هیچ بەرهەمێک نەنێردراوە.',
  ),
};
