import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/store.dart';
import '../core/firebase_phone.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import '../core/brand.dart';
import '../core/appearance.dart';

String buyerAuthRedirect() => kIsWeb
    ? '${Uri.base.origin}${Uri.base.path}'
    : 'com.zibaexpress.buyer://auth/';

class BuyerAuthScreen extends ConsumerStatefulWidget {
  const BuyerAuthScreen({super.key, this.recovery = false});
  final bool recovery;
  @override
  ConsumerState<BuyerAuthScreen> createState() => _BuyerAuthState();
}

class _BuyerAuthState extends ConsumerState<BuyerAuthScreen> {
  static const phoneAvailable =
      !kIsWeb || String.fromEnvironment('FIREBASE_WEB_APP_ID') != '';
  final firebasePhone = FirebasePhone();
  final form = GlobalKey<FormState>();
  final email = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController(),
      name = TextEditingController(),
      phone = TextEditingController(),
      code = TextEditingController();
  bool signup = false,
      phoneMode = false,
      sent = false,
      busy = false,
      hidden = true,
      reset = false,
      failed = false;
  String? message;
  String sentPhone = '';
  int remaining = 0;
  Timer? timer;
  String t(String en, String ar, String ku) {
    final l = ref.read(localeProvider);
    return l == 'ar'
        ? ar
        : l == 'ckb'
        ? ku
        : en;
  }

  Map<String, dynamic> providers = {};
  @override
  void initState() {
    super.initState();
    loadProviders();
  }

  Future<void> loadProviders() async {
    try {
      final config = AppConfig.fromEnvironment();
      final response = await http
          .get(
            Uri.parse('${config.url}/auth/v1/settings'),
            headers: {'apikey': config.publishableKey},
          )
          .timeout(const Duration(seconds: 8));
      if (mounted && response.statusCode == 200) {
        final flags =
            jsonDecode(response.body)['external'] as Map<String, dynamic>;
        setState(() => providers = flags);
      }
    } catch (_) {
      // When settings are unreachable, let the authentication endpoint handle the request.
    }
  }

  String get unavailable =>
      t('Currently unavailable', 'غير متاح حالياً', 'ئێستا بەردەست نییە');

  Widget socialButton(OAuthProvider provider, String brand, IconData? icon) {
    final available = providers[provider.name] != false;
    final label = signup
        ? t(
            'Sign up with $brand',
            'إنشاء حساب عبر $brand',
            'تۆماربوون بە $brand',
          )
        : t(
            'Continue with $brand',
            'المتابعة عبر $brand',
            'بەردەوام بە بە $brand',
          );
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: !available || busy
          ? null
          : () => run(() async {
              final launched = await db.auth.signInWithOAuth(
                provider,
                redirectTo: buyerAuthRedirect(),
              );
              if (!launched) throw StateError('Could not open authentication');
            }),
      icon: icon != null
          ? Icon(icon)
          : Image.asset(
              'assets/brands/google.png',
              width: 20,
              height: 20,
              excludeFromSemantics: true,
            ),
      label: Text(
        available ? label : '$label · $unavailable',
        textAlign: TextAlign.center,
      ),
    );
  }

  String get normalizedPhone {
    var v = phone.text.replaceAll(RegExp(r'[\s()-]'), '');
    if (v.startsWith('00')) v = '+${v.substring(2)}';
    if (v.startsWith('0')) v = v.substring(1);
    if (v.startsWith('964')) return '+$v';
    if (!v.startsWith('+')) v = '+964$v';
    return v;
  }

  void cooldown() {
    timer?.cancel();
    setState(() => remaining = 60);
    timer = Timer.periodic(const Duration(seconds: 1), (v) {
      if (!mounted) {
        v.cancel();
        return;
      }
      setState(() => remaining--);
      if (remaining <= 0) v.cancel();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    for (final c in [email, password, confirm, name, phone, code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      message = null;
      failed = false;
    });
    try {
      await task().timeout(Duration(seconds: phoneMode ? 100 : 30));
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(() {
          failed = true;
          message = e.message ?? e.code;
        });
      }
    } on FunctionException catch (e) {
      final details = e.details;
      final reason = details is Map ? details['error'] : null;
      if (mounted) {
        setState(() {
          failed = true;
          if (reason == 'register_first') {
            // Return to the number form so the registration action is visible.
            sent = false;
            code.clear();
            timer?.cancel();
            remaining = 0;
          }
          message = reason == 'register_first'
              ? t(
                  'This number is not registered with a verified account. Please sign up first. If you already have an account, sign in with email or Google and verify your number in Profile settings.',
                  'هذا الرقم غير مسجل بحساب موثّق. يرجى إنشاء حساب أولاً. إذا كان لديك حساب، سجّل الدخول بالبريد أو Google ووثّق رقمك في إعدادات الملف الشخصي.',
                  'ئەم ژمارەیە بە هەژمارێکی پشتڕاستکراو تۆمار نەکراوە. تکایە سەرەتا تۆمار ببە. ئەگەر هەژمارت هەیە، بە ئیمەیڵ یان Google بچۆ ژوورەوە و ژمارەکەت لە ڕێکخستنەکانی پرۆفایل پشتڕاست بکەرەوە.',
                )
              : reason == 'use_original_signin'
              ? t(
                  'Use your original sign-in method.',
                  'استخدم طريقة تسجيل الدخول الأصلية.',
                  'بە ڕێگای سەرەتایی بچۆ ژوورەوە.',
                )
              : t(
                  'Phone sign-in could not finish. Try email or request a new code.',
                  'تعذر إكمال الدخول. جرّب البريد أو اطلب رمزاً جديداً.',
                  'چوونەژوورەوە تەواو نەبوو. ئیمەیڵ یان کۆدێکی نوێ تاقی بکەوە.',
                );
        });
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          failed = true;
          final m = e.message.toLowerCase();
          message =
              m.contains('provider') ||
                  m.contains('unsupported') ||
                  m.contains('sms')
              ? t(
                  'This sign-in service is not configured yet. Please use email.',
                  'خدمة الدخول هذه غير مهيأة بعد. استخدم البريد الإلكتروني.',
                  'ئەم خزمەتە هێشتا ئامادە نەکراوە. ئیمەیڵ بەکاربهێنە.',
                )
              : m.contains('rate')
              ? t(
                  'Too many attempts. Please wait before trying again.',
                  'محاولات كثيرة. انتظر ثم حاول مجدداً.',
                  'هەوڵەکان زۆرن. چاوەڕێ بکە و دووبارە هەوڵ بدە.',
                )
              : m.contains('invalid')
              ? t(
                  'Check your phone/email and password. If you have not set a password, use Forgot password. New customers should sign up.',
                  'تحقق من المعلومات أو رمز التحقق وحاول مجدداً.',
                  'زانیاری یان کۆدی پشتڕاستکردنەوە بپشکنە.',
                )
              : e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          failed = true;
          message = t(
            'Could not connect. Check your internet and try again.',
            'تعذر الاتصال. تحقق من الإنترنت وحاول مجدداً.',
            'پەیوەندی سەرنەکەوت. ئینتەرنێت بپشکنە.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    await run(() async {
      if (widget.recovery) {
        await db.auth.updateUser(UserAttributes(password: password.text));
        if (mounted) context.go('/account');
      } else if (phoneMode) {
        if (!signup && !reset) {
          await db.auth.signInWithPassword(
            phone: normalizedPhone,
            password: password.text,
          );
          return;
        }
        if (sent) {
          await firebasePhone.signIn(
            code.text.trim(),
            signup: signup,
            name: name.text,
            password: password.text,
            resetPassword: reset,
          );
        } else {
          await firebasePhone.send(normalizedPhone);
          if (firebasePhone.canAutoConfirm) {
            await firebasePhone.signIn(
              '',
              signup: signup,
              name: name.text,
              password: password.text,
              resetPassword: reset,
            );
            return;
          }
          if (mounted) {
            setState(() {
              sentPhone = normalizedPhone;
              sent = true;
            });
            cooldown();
          }
        }
      } else if (reset) {
        await db.auth.resetPasswordForEmail(
          email.text.trim(),
          redirectTo: buyerAuthRedirect(),
        );
        if (mounted) {
          setState(
            () => message = t(
              'If this email has an account, a reset link is on its way.',
              'إذا كان البريد مسجلاً فستصلك رسالة لاستعادة كلمة المرور.',
              'ئەگەر ئیمەیڵەکە تۆمارکراوە، بەستەری نوێکردنەوە دەنێردرێت.',
            ),
          );
          cooldown();
        }
      } else if (signup) {
        final response = await db.auth.signUp(
          email: email.text.trim(),
          password: password.text,
          data: {'full_name': name.text.trim()},
          emailRedirectTo: buyerAuthRedirect(),
        );
        if (mounted && response.session == null) {
          setState(
            () => message = t(
              'Check your email to confirm your account, then sign in.',
              'تحقق من بريدك لتأكيد الحساب ثم سجل الدخول.',
              'ئیمەیڵەکەت بپشکنە بۆ پشتڕاستکردنەوە، پاشان بچۆ ژوورەوە.',
            ),
          );
        }
      } else {
        await db.auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    });
  }

  InputDecoration decoration(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, size: 21),
    filled: true,
    fillColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: Color(0xffcecbd9)),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    ref.watch(localeProvider);
    return Scaffold(
      backgroundColor: const Color(0xfffaf9fd),
      appBar: AppBar(
        backgroundColor: const Color(0xfffaf9fd),
        leading: signup || reset
            ? BackButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        signup = false;
                        reset = false;
                        sent = false;
                        phoneMode = false;
                        message = null;
                        code.clear();
                      }),
              )
            : null,
        actions: [
          PopupMenuButton<String>(
            tooltip: t('Language', 'اللغة', 'زمان'),
            child: Container(
              margin: const EdgeInsetsDirectional.only(end: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xffd6d3df)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.language_rounded, size: 18),
                  const SizedBox(width: 6),
                  Text(t('English', 'العربية', 'کوردی')),
                  const Icon(Icons.expand_more, size: 18),
                ],
              ),
            ),
            onSelected: (v) => ref.read(localeProvider.notifier).set(v),
            itemBuilder: (_) => [
              for (final item in [
                ('en', 'English'),
                ('ar', 'العربية'),
                ('ckb', 'کوردی'),
              ])
                PopupMenuItem(value: item.$1, child: Text(item.$2)),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 18),
              children: [
                const Center(child: Wordmark(size: 36)),
                const SizedBox(height: 12),
                Text(
                  widget.recovery
                      ? t(
                          'Set a new password',
                          'اختر كلمة مرور جديدة',
                          'وشەی نهێنی نوێ',
                        )
                      : reset
                      ? t(
                          'Forgot your password?',
                          'نسيت كلمة المرور؟',
                          'وشەی نهێنیت بیرچووە؟',
                        )
                      : sent
                      ? t(
                          'Check your phone',
                          'تحقق من هاتفك',
                          'تەلەفۆنەکەت بپشکنە',
                        )
                      : signup
                      ? t('Create account', 'إنشاء حساب', 'دروستکردنی هەژمار')
                      : t('Sign in', 'تسجيل الدخول', 'چوونەژوورەوە'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 25,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  sent
                      ? t(
                          'Enter the code sent to $sentPhone',
                          'أدخل الرمز المرسل إلى $sentPhone',
                          'کۆدەکە بنووسە کە نێردرا بۆ $sentPhone',
                        )
                      : widget.recovery || reset
                      ? t(
                          'Recover access to your account',
                          'استعادة الوصول إلى حسابك',
                          'گەڕاندنەوەی دەستگەیشتن بە هەژمارەکەت',
                        )
                      : signup
                      ? t(
                          'Join ZibaExpress in seconds',
                          'انضم إلى ZibaExpress خلال ثوانٍ',
                          'لە چەند چرکەیەکدا ببە بە ئەندامی ZibaExpress',
                        )
                      : t(
                          'Welcome back to ZibaExpress',
                          'مرحباً بعودتك إلى ZibaExpress',
                          'بەخێربێیتەوە بۆ ZibaExpress',
                        ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                if (!widget.recovery && !reset && !sent) ...[
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                        value: false,
                        icon: const Icon(Icons.mail_outline),
                        label: Text(t('Email', 'البريد', 'ئیمەیڵ')),
                      ),
                      ButtonSegment(
                        value: true,
                        enabled: phoneAvailable,
                        icon: const Icon(Icons.phone_outlined),
                        label: Text(
                          phoneAvailable
                              ? t('Phone', 'الهاتف', 'تەلەفۆن')
                              : t(
                                  'Phone · unavailable',
                                  'الهاتف · غير متاح',
                                  'تەلەفۆن · بەردەست نییە',
                                ),
                        ),
                      ),
                    ],
                    selected: {phoneMode},
                    onSelectionChanged: busy
                        ? null
                        : (v) => setState(() {
                            phoneMode = v.first;
                            message = null;
                            form.currentState?.reset();
                          }),
                  ),
                  const SizedBox(height: 10),
                ],
                AutofillGroup(
                  child: Form(
                    key: form,
                    child: Column(
                      children: [
                        if (signup && !reset && !sent && !widget.recovery) ...[
                          TextFormField(
                            controller: name,
                            enabled: !busy,
                            autofillHints: const [AutofillHints.name],
                            textCapitalization: TextCapitalization.words,
                            decoration: decoration(
                              t('Full name', 'الاسم الكامل', 'ناوی تەواو'),
                              Icons.person_outline,
                            ),
                            validator: (v) => v!.trim().length < 2
                                ? t(
                                    'Enter your name',
                                    'أدخل اسمك',
                                    'ناوت بنووسە',
                                  )
                                : null,
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (!widget.recovery && !phoneMode) ...[
                          TextFormField(
                            controller: email,
                            enabled: !busy,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            autocorrect: false,
                            textDirection: TextDirection.ltr,
                            decoration: decoration(
                              t(
                                'Email address',
                                'البريد الإلكتروني',
                                'ناونیشانی ئیمەیڵ',
                              ),
                              Icons.mail_outline,
                            ),
                            validator: (v) =>
                                RegExp(
                                  r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                ).hasMatch(v!.trim())
                                ? null
                                : t(
                                    'Enter a valid email',
                                    'أدخل بريداً صحيحاً',
                                    'ئیمەیڵێکی دروست بنووسە',
                                  ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (phoneMode && !widget.recovery) ...[
                          if (!sent)
                            TextFormField(
                              controller: phone,
                              enabled: !busy,
                              keyboardType: TextInputType.phone,
                              autofillHints: const [
                                AutofillHints.telephoneNumber,
                              ],
                              textDirection: TextDirection.ltr,
                              decoration: decoration(
                                t(
                                  'Phone number · +964',
                                  'رقم الهاتف · +964',
                                  'ژمارەی تەلەفۆن · +964',
                                ),
                                Icons.phone_outlined,
                              ).copyWith(hintText: '0750 123 4567'),
                              validator: (_) =>
                                  RegExp(
                                    r'^\+[1-9][0-9]{7,14}$',
                                  ).hasMatch(normalizedPhone)
                                  ? null
                                  : t(
                                      'Enter a valid phone number',
                                      'أدخل رقماً صحيحاً',
                                      'ژمارەیەکی دروست بنووسە',
                                    ),
                            ),
                          if (sent)
                            TextFormField(
                              controller: code,
                              enabled: !busy,
                              keyboardType: TextInputType.number,
                              autofillHints: const [AutofillHints.oneTimeCode],
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 26,
                                letterSpacing: 8,
                              ),
                              decoration: decoration(
                                t(
                                  'Verification code',
                                  'رمز التحقق',
                                  'کۆدی پشتڕاستکردنەوە',
                                ),
                                Icons.sms_outlined,
                              ),
                              validator: (v) =>
                                  RegExp(r'^\d{6,10}$').hasMatch(v!.trim())
                                  ? null
                                  : t(
                                      'Enter the complete code',
                                      'أدخل الرمز كاملاً',
                                      'کۆدەکە بە تەواوی بنووسە',
                                    ),
                            ),
                        ],
                        if ((!reset || phoneMode) && !sent) ...[
                          if (phoneMode && !widget.recovery)
                            const SizedBox(height: 12),
                          TextFormField(
                            controller: password,
                            enabled: !busy,
                            obscureText: hidden,
                            autocorrect: false,
                            autofillHints: [
                              signup || widget.recovery || (phoneMode && reset)
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password,
                            ],
                            decoration:
                                decoration(
                                  t('Password', 'كلمة المرور', 'وشەی نهێنی'),
                                  Icons.lock_outline,
                                ).copyWith(
                                  suffixIcon: IconButton(
                                    tooltip: t(
                                      'Show or hide password',
                                      'إظهار أو إخفاء كلمة المرور',
                                      'پیشاندان یان شاردنەوەی وشەی نهێنی',
                                    ),
                                    onPressed: () =>
                                        setState(() => hidden = !hidden),
                                    icon: Icon(
                                      hidden
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                            validator: (v) =>
                                v!.isEmpty ||
                                    ((signup ||
                                            widget.recovery ||
                                            (phoneMode && reset)) &&
                                        v.length < 8)
                                ? t(
                                    'Use at least 8 characters',
                                    'استخدم 8 أحرف على الأقل',
                                    'لانیکەم ٨ پیت بەکاربهێنە',
                                  )
                                : null,
                          ),
                          if (signup ||
                              widget.recovery ||
                              (phoneMode && reset)) ...[
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: confirm,
                              enabled: !busy,
                              obscureText: hidden,
                              autofillHints: const [AutofillHints.newPassword],
                              decoration: decoration(
                                t(
                                  'Confirm password',
                                  'تأكيد كلمة المرور',
                                  'پشتڕاستکردنەوەی وشەی نهێنی',
                                ),
                                Icons.lock_outline,
                              ),
                              validator: (v) => v == password.text
                                  ? null
                                  : t(
                                      'Passwords do not match',
                                      'كلمتا المرور غير متطابقتين',
                                      'وشە نهێنییەکان یەکسان نین',
                                    ),
                            ),
                          ],
                          if (!signup && !widget.recovery && !reset)
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFFFF1744),
                                  textStyle: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                onPressed: busy
                                    ? null
                                    : () => setState(() {
                                        reset = true;
                                        password.clear();
                                        confirm.clear();
                                        message = null;
                                      }),
                                child: Text(
                                  t(
                                    'Forgot password?',
                                    'نسيت كلمة المرور؟',
                                    'وشەی نهێنیت بیرچووە؟',
                                  ),
                                ),
                              ),
                            ),
                        ],
                        const SizedBox(height: 10),
                        if (message != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                message!,
                                style: TextStyle(
                                  color: failed ? colors.error : colors.primary,
                                ),
                              ),
                            ),
                          ),
                        SizedBox(
                          width: double.infinity,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              gradient: LinearGradient(
                                colors: [
                                  colors.primary,
                                  AppPalette.of(context).bar,
                                ],
                              ),
                            ),
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                disabledForegroundColor: Colors.white70,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed:
                                  busy || (reset && !sent && remaining > 0)
                                  ? null
                                  : submit,
                              child: busy
                                  ? const SizedBox.square(
                                      dimension: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      widget.recovery
                                          ? t(
                                              'Save password',
                                              'حفظ كلمة المرور',
                                              'پاشەکەوتکردنی وشەی نهێنی',
                                            )
                                          : reset && !sent
                                          ? (phoneMode
                                                ? t(
                                                    'Send verification code',
                                                    'إرسال رمز التحقق',
                                                    'ناردنی کۆدی پشتڕاستکردنەوە',
                                                  )
                                                : t(
                                                    'Send reset link',
                                                    'إرسال رابط الاستعادة',
                                                    'ناردنی بەستەری نوێکردنەوە',
                                                  ))
                                          : phoneMode && (signup || reset)
                                          ? (sent
                                                ? t(
                                                    'Verify & continue',
                                                    'تحقق وتابع',
                                                    'پشتڕاستکردنەوە و بەردەوامبوون',
                                                  )
                                                : t(
                                                    'Send verification code',
                                                    'إرسال رمز التحقق',
                                                    'ناردنی کۆدی پشتڕاستکردنەوە',
                                                  ))
                                          : signup
                                          ? t(
                                              'Create account',
                                              'إنشاء حساب',
                                              'دروستکردنی هەژمار',
                                            )
                                          : t(
                                              'Sign in',
                                              'تسجيل الدخول',
                                              'چوونەژوورەوە',
                                            ),
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (sent) ...[
                  TextButton(
                    onPressed: busy || remaining > 0
                        ? null
                        : () => run(() async {
                            await firebasePhone.send(sentPhone);
                            if (mounted) cooldown();
                          }),
                    child: Text(
                      remaining > 0
                          ? '${t('Resend in', 'إعادة الإرسال بعد', 'ناردنەوە دوای')} $remaining s'
                          : t(
                              'Resend code',
                              'إعادة إرسال الرمز',
                              'ناردنەوەی کۆد',
                            ),
                    ),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            sent = false;
                            code.clear();
                          }),
                    child: Text(
                      t(
                        'Change phone number',
                        'تغيير رقم الهاتف',
                        'گۆڕینی ژمارەی تەلەفۆن',
                      ),
                    ),
                  ),
                ],
                if (!widget.recovery && !reset && !sent) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        const Expanded(child: Divider()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            t(
                              'Or continue with',
                              'أو تابع عبر',
                              'یان بەردەوام بە بە',
                            ),
                          ),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),
                  ),
                  socialButton(OAuthProvider.google, 'Google', null),
                  if (defaultTargetPlatform != TargetPlatform.android) ...[
                    const SizedBox(height: 8),
                    socialButton(OAuthProvider.apple, 'Apple', Icons.apple),
                  ],
                ],
                if (!widget.recovery && !sent)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            if (reset) {
                              reset = false;
                            } else {
                              signup = !signup;
                            }
                            message = null;
                            form.currentState?.reset();
                          }),
                    child: Text(
                      reset
                          ? t(
                              'Back to sign in',
                              'العودة لتسجيل الدخول',
                              'گەڕانەوە بۆ چوونەژوورەوە',
                            )
                          : signup
                          ? t(
                              'Already a member? Sign in',
                              'لديك حساب؟ سجل الدخول',
                              'هەژمارت هەیە؟ بچۆ ژوورەوە',
                            )
                          : t(
                              'New here? Create an account',
                              'جديد هنا؟ أنشئ حساباً',
                              'نوێیت؟ هەژمار دروست بکە',
                            ),
                    ),
                  ),
                if (!widget.recovery)
                  TextButton(
                    onPressed: busy ? null : () => context.go('/'),
                    child: Text(
                      t(
                        'Continue browsing',
                        'متابعة التصفح',
                        'بەردەوام بە لە گەڕان',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
