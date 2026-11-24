import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/firebase_phone.dart';
import '../core/store.dart';

class VerifyBuyerPhone extends ConsumerStatefulWidget {
  const VerifyBuyerPhone({super.key, this.onVerified, this.initialPhone});
  final VoidCallback? onVerified;
  final String? initialPhone;
  @override
  ConsumerState<VerifyBuyerPhone> createState() => _VerifyBuyerPhoneState();
}

class _VerifyBuyerPhoneState extends ConsumerState<VerifyBuyerPhone> {
  final phone = TextEditingController(), code = TextEditingController();
  final verification = FirebasePhone();
  bool busy = false, sent = false;
  String target = '', message = '';
  int seconds = 0;
  Timer? timer;
  String t(String en, String ar, String ku) {
    final l = ref.read(localeProvider);
    return l == 'ar'
        ? ar
        : l == 'ckb'
        ? ku
        : en;
  }

  @override
  void initState() {
    super.initState();
    phone.text = widget.initialPhone ?? '';
  }

  @override
  void dispose() {
    timer?.cancel();
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> act(bool verify) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (verify) {
        await verification.confirm(code.text.trim());
        final result = await db.auth.getUser();
        if (result.user?.phoneConfirmedAt == null ||
            (result.user?.phone ?? '').replaceAll('+', '') !=
                target.replaceAll('+', '')) {
          throw StateError('Not verified');
        }
        if (mounted) {
          widget.onVerified?.call();
          if (widget.onVerified == null) Navigator.pop(context, true);
        }
      } else {
        final n = normalizeBuyerPhone(phone.text);
        if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(n)) {
          throw const FormatException();
        }
        await verification.send(n);
        if (mounted) {
          setState(() {
            target = n;
            sent = true;
            seconds = 60;
            message = '';
          });
          timer?.cancel();
          timer = Timer.periodic(const Duration(seconds: 1), (v) {
            if (!mounted) {
              v.cancel();
              return;
            }
            setState(() => seconds--);
            if (seconds <= 0) v.cancel();
          });
        }
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        final details = switch (error.code) {
          'invalid-verification-code' => t(
            'Incorrect code. Try again.',
            'الرمز غير صحيح. حاول مجدداً.',
            'کۆدەکە هەڵەیە. دووبارە هەوڵ بدەرەوە.',
          ),
          'session-expired' => t(
            'Code expired. Request a new code.',
            'انتهت صلاحية الرمز. اطلب رمزاً جديداً.',
            'کۆدەکە بەسەرچووە. کۆدێکی نوێ داوا بکە.',
          ),
          'too-many-requests' => t(
            'Too many attempts. Try later.',
            'محاولات كثيرة. حاول لاحقاً.',
            'هەوڵەکان زۆرن. دواتر هەوڵ بدەرەوە.',
          ),
          'network-request-failed' => t(
            'Check your internet connection.',
            'تحقق من اتصال الإنترنت.',
            'پەیوەندی ئینتەرنێت بپشکنە.',
          ),
          _ => t(
            'Phone verification failed.',
            'تعذر التحقق من الهاتف.',
            'پشتڕاستکردنەوەی ژمارە سەرنەکەوت.',
          ),
        };
        setState(() => message = '$details (Firebase: ${error.code})');
      }
    } on FunctionException catch (error) {
      if (mounted) {
        setState(
          () => message = t(
            'Code accepted, but saving your phone failed. Contact support. Server status: ${error.status}',
            'تم قبول الرمز، لكن تعذر حفظ الرقم. تواصل مع الدعم. حالة الخادم: ${error.status}',
            'کۆدەکە پەسەندکرا، بەڵام ژمارە پاشەکەوت نەکرا. پەیوەندی بە پشتگیری بکە. ${error.status}',
          ),
        );
      }
    } on MissingPluginException catch (_) {
      if (mounted) {
        setState(
          () => message = t(
            'Install the latest app build to enable phone verification.',
            'ثبّت أحدث نسخة من التطبيق لتفعيل التحقق من الهاتف.',
            'نوێترین وەشانی ئەپ دابمەزرێنە بۆ پشتڕاستکردنەوەی ژمارە.',
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = t(
            'Unable to verify. Check the number/code and try again. SMS must be enabled by the store.',
            'تعذر التحقق. تحقق من الرقم أو الرمز. يجب تفعيل خدمة الرسائل.',
            'پشتڕاستکردنەوە سەرنەکەوت. ژمارە یان کۆد بپشکنە. خزمەتی SMS دەبێت چالاک بێت.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(localeProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t('Verify your phone', 'تحقق من رقمك', 'ژمارەکەت پشتڕاست بکەوە'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Icon(Icons.verified_user_outlined, size: 56),
          const SizedBox(height: 20),
          Text(
            t(
              'Verify your phone before placing an order.',
              'تحقق من رقم الهاتف قبل إتمام الطلب.',
              'پێش داواکردن ژمارەکەت پشتڕاست بکەوە.',
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: phone,
            enabled: !busy && !sent,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: t('Phone · +964', 'الهاتف · +964', 'تەلەفۆن · +964'),
            ),
          ),
          if (sent) ...[
            const SizedBox(height: 16),
            TextField(
              controller: code,
              enabled: !busy,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: t('SMS code', 'رمز الرسالة', 'کۆدی SMS'),
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (message.isNotEmpty)
            Text(
              message,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          FilledButton(
            onPressed: busy ? null : () => act(sent),
            child: Text(
              sent
                  ? t('Verify number', 'تأكيد الرقم', 'پشتڕاستکردنەوە')
                  : t('Send code', 'إرسال الرمز', 'ناردنی کۆد'),
            ),
          ),
          if (sent)
            TextButton(
              onPressed: busy || seconds > 0 ? null : () => act(false),
              child: Text(
                seconds > 0
                    ? '$seconds s'
                    : t('Resend code', 'إعادة الإرسال', 'ناردنەوە'),
              ),
            ),
          if (sent)
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      sent = false;
                      code.clear();
                    }),
              child: Text(t('Change number', 'تغيير الرقم', 'گۆڕینی ژمارە')),
            ),
        ],
      ),
    );
  }
}

String normalizeBuyerPhone(String value) {
  var n = value.replaceAll(RegExp(r'[\s()-]'), '');
  if (n.isEmpty) return '';
  if (n.startsWith('00')) return '+${n.substring(2)}';
  if (n.startsWith('+')) return n;
  if (n.startsWith('964')) return '+$n';
  if (n.startsWith('0')) n = n.substring(1);
  return '+964$n';
}
