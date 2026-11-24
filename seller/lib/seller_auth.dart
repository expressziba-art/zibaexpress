import 'dart:async';
import 'package:flutter/foundation.dart';
import 'seller_language.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef Json = Map<String, dynamic>;
SupabaseClient get db => Supabase.instance.client;
final sessionProvider = StreamProvider<AuthState>(
  (ref) => db.auth.onAuthStateChange,
);

class SellerAuthScreen extends StatefulWidget {
  const SellerAuthScreen({super.key});

  @override
  State<SellerAuthScreen> createState() => _SellerAuthScreenState();
}

class _SellerAuthScreenState extends State<SellerAuthScreen> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = false;
  bool showPassword = false;
  DateTime? lastEmailSent;
  bool busy = false;
  String? message;

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final response = await (register
          ? db.auth.signUp(
              email: email.text.trim(),
              password: password.text,
              emailRedirectTo: sellerAuthRedirect,
            )
          : db.auth.signInWithPassword(
              email: email.text.trim(),
              password: password.text,
            )).timeout(const Duration(seconds: 25));
      if (!mounted) return;
      if (response.session != null) {
        Navigator.of(context).pop();
      } else {
        setState(
          () => message =
              'Check your email to confirm your account, then sign in here.',
        );
      }
    } on TimeoutException {
      if (mounted) setState(() => message = 'The connection timed out. Check your connection and try again.');
    } on AuthException catch (error) {
      if (mounted) setState(() => message = error.message);
    } catch (_) {
      if (mounted) setState(() => message = 'Could not connect. Try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> sendEmail(bool confirmation) async {
    if (busy) return;
    if (!email.text.trim().contains('@')) {
      setState(() => message = 'Enter your email');
      return;
    }
    if (lastEmailSent != null && DateTime.now().difference(lastEmailSent!).inSeconds < 60) {
      setState(() => message = 'Wait a minute before requesting another email.');
      return;
    }
    setState(() { busy = true; message = null; });
    try {
      if (confirmation) {
        await db.auth.resend(type: OtpType.signup, email: email.text.trim(), emailRedirectTo: sellerAuthRedirect)
            .timeout(const Duration(seconds: 25));
      } else {
        await db.auth.resetPasswordForEmail(email.text.trim(), redirectTo: sellerAuthRedirect)
            .timeout(const Duration(seconds: 25));
      }
      lastEmailSent = DateTime.now();
      if (mounted) setState(() => message = 'If your account is eligible, an email has been sent. Open the link on this device.');
    } catch (_) {
      if (mounted) setState(() => message = 'Could not send the email. Please wait a minute and try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: SellerText(register ? 'Create seller account' : 'Seller sign in'),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              TextFormField(
                controller: email,
                enabled: !busy,
                decoration: InputDecoration(
                  labelText: SellerLanguage.translate(context, 'Email'),
                ),
                keyboardType: TextInputType.emailAddress,
                validator: (value) =>
                    value?.contains('@') == true ? null : 'Enter your email',
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: password,
                enabled: !busy,
                obscureText: !showPassword,
                onFieldSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  labelText: SellerLanguage.translate(context, 'Password'),
                  suffixIcon: IconButton(tooltip: showPassword ? 'Hide password' : 'Show password', onPressed: () => setState(() => showPassword = !showPassword), icon: Icon(showPassword ? Icons.visibility_off : Icons.visibility)),
                ),
                validator: (value) => (value?.length ?? 0) >= (register ? 8 : 1)
                    ? null
                    : 'Enter a valid password',
              ),
              const SizedBox(height: 16),
              if (message != null) Semantics(liveRegion: true, child: SellerText(message!)),
              FilledButton(
                onPressed: busy ? null : submit,
                child: SellerText(
                  busy
                      ? 'Please wait…'
                      : register
                      ? 'Create account'
                      : 'Sign in',
                ),
              ),
              TextButton(onPressed: busy ? null : () => sendEmail(false),
                child: const SellerText('Forgot password?')),
              TextButton(onPressed: busy ? null : () => sendEmail(true),
                child: const SellerText('Resend confirmation email')),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        register = !register;
                        message = null;
                      }),
                child: SellerText(
                  register ? 'Back to sign in' : 'Create an account',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

String get sellerAuthRedirect => kIsWeb
    ? Uri.base.replace(query: '', fragment: '').toString()
    : 'com.zibaexpress.sellers://auth/callback';

class SellerRecoveryGate extends StatefulWidget {
  const SellerRecoveryGate({super.key, required this.child});
  final Widget child;
  @override
  State<SellerRecoveryGate> createState() => _SellerRecoveryGateState();
}
class _SellerRecoveryGateState extends State<SellerRecoveryGate> {
  StreamSubscription<AuthState>? subscription;
  bool recovering = false;
  @override
  void initState() {
    super.initState();
    subscription = db.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery && mounted && !recovering) {
        recovering = true;
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SellerNewPassword()))
          .whenComplete(() => recovering = false);
      }
    });
  }
  @override
  void dispose() { subscription?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) => widget.child;
}
class SellerNewPassword extends StatefulWidget {
  const SellerNewPassword({super.key});
  @override
  State<SellerNewPassword> createState() => _SellerNewPasswordState();
}
class _SellerNewPasswordState extends State<SellerNewPassword> {
  final form = GlobalKey<FormState>();
  final password = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() { password.dispose(); super.dispose(); }
  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() { busy = true; error = null; });
    try {
      await db.auth.updateUser(UserAttributes(password: password.text)).timeout(const Duration(seconds: 25));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: SellerText('Password updated')));
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Could not save your password. Try again.');
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const SellerText('Choose a new password')),
    body: Form(key: form, child: ListView(padding: const EdgeInsets.all(24), children: [
      TextFormField(controller: password, enabled: !busy, obscureText: true,
        decoration: InputDecoration(labelText: SellerLanguage.translate(context, 'New password')),
        validator: (v) => (v?.length ?? 0) >= 8 ? null : SellerLanguage.translate(context, 'Use at least 8 characters')),
      const SizedBox(height: 16),
      TextFormField(enabled: !busy, obscureText: true,
        decoration: InputDecoration(labelText: SellerLanguage.translate(context, 'Confirm password')),
        validator: (v) => v == password.text ? null : SellerLanguage.translate(context, 'Passwords do not match')),
      if (error != null) SellerText(error!),
      FilledButton(onPressed: busy ? null : save, child: SellerText(busy ? 'Please wait…' : 'Save password')),
    ])),
  );
}
