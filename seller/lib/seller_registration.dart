import 'seller_language.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'seller_auth.dart';
import 'seller_dashboard.dart';

final sellerApplicationProvider = FutureProvider.autoDispose<Json?>((
  ref,
) async {
  ref.watch(sessionProvider);
  final user = db.auth.currentUser;
  if (user == null) return null;
  return db
      .from('seller_applications')
      .select()
      .eq('user_id', user.id)
      .maybeSingle().timeout(const Duration(seconds: 25));
});

class SellerRegistrationScreen extends ConsumerStatefulWidget {
  const SellerRegistrationScreen({super.key});

  @override
  ConsumerState<SellerRegistrationScreen> createState() =>
      _SellerRegistrationScreenState();
}

class _SellerRegistrationScreenState
    extends ConsumerState<SellerRegistrationScreen> {
  final form = GlobalKey<FormState>();
  final fields = {
    'store_name': 'Store name',
    'contact_name': 'Contact name',
    'phone': 'Phone number',
    'city': 'Pickup city',
  };
  final values = <String, String>{};
  bool saving = false;
  String? error;

  Future<void> submit() async {
    if (saving || !form.currentState!.validate()) return;
    form.currentState!.save();
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await db.from('seller_applications').insert(values);
      if (mounted) ref.invalidate(sellerApplicationProvider);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not submit your application. Refresh to check its status or try again.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final application = ref.watch(sellerApplicationProvider);
    final store = application.asData?.value;
    if (store != null && store['status'] == 'approved') {
      return SellerDashboard(
        store: store,
        onRefresh: () => ref.invalidate(sellerApplicationProvider),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const SellerText('ZibaExpress Sellers')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              DropdownButtonFormField<String>(
                initialValue: SellerLanguage.of(context).code,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.language),
                  labelText: SellerLanguage.translate(context, 'Language'),
                ),
                items: const [
                  DropdownMenuItem(value: 'en', child: Text('English')),
                  DropdownMenuItem(value: 'ar', child: Text('العربية')),
                  DropdownMenuItem(value: 'ckb', child: Text('کوردیی سۆرانی')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    SellerLanguage.of(context).setLanguage(value);
                  }
                },
              ),
              const SizedBox(height: 24),
              const Icon(Icons.storefront_outlined, size: 48),
              const SizedBox(height: 16),
              SellerText(
                'Open your store',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SellerText(
                'Apply to sell on ZibaExpress. Our team reviews every application.',
              ),
              const SizedBox(height: 24),
              if (db.auth.currentUser == null)
                FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SellerAuthScreen(),
                    ),
                  ),
                  child: const SellerText('Sign in or create an account'),
                )
              else
                application.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => OutlinedButton(
                    onPressed: () => ref.invalidate(sellerApplicationProvider),
                    child: const SellerText(
                      'Could not load application. Retry',
                    ),
                  ),
                  data: (row) {
                    if (row != null) {
                      final status = switch (row['status']) {
                        'rejected' => 'Application declined',
                        'suspended' => 'Store suspended',
                        _ => 'Application under review',
                      };
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.store_outlined),
                              title: SellerText(row['store_name'] as String),
                              subtitle: SellerText(status),
                              trailing: IconButton(
                                tooltip: 'Refresh application status',
                                icon: const Icon(Icons.refresh),
                                onPressed: () =>
                                    ref.invalidate(sellerApplicationProvider),
                              ),
                            ),
                          ),
                        ],
                      );
                    }
                    return Form(
                      key: form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final field in fields.entries)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: TextFormField(
                                enabled: !saving,
                                decoration: InputDecoration(
                                  labelText: SellerLanguage.translate(
                                    context,
                                    field.value,
                                  ),
                                ),
                                keyboardType: field.key == 'phone'
                                    ? TextInputType.phone
                                    : TextInputType.text,
                                validator: (input) {
                                  final value = input?.trim() ?? '';
                                  if (field.key == 'phone') {
                                    final digits = value.replaceAll(
                                      RegExp(r'[^0-9]'),
                                      '',
                                    );
                                    if (!RegExp(r'^[+0-9 ()-]{7,24}$')
                                            .hasMatch(value) ||
                                        digits.length < 7 ||
                                        digits.length > 15) {
                                      return 'Enter a valid phone number';
                                    }
                                  } else if (value.length < 2 ||
                                      value.length > 80) {
                                    return 'Enter 2 to 80 characters';
                                  }
                                  return null;
                                },
                                onSaved: (value) =>
                                    values[field.key] = value!.trim(),
                              ),
                            ),
                          if (error != null)
                            SellerText(
                              error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          FilledButton(
                            onPressed: saving ? null : submit,
                            child: SellerText(
                              saving ? 'Submitting…' : 'Submit application',
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
