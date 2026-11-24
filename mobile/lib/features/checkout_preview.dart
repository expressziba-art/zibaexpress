import 'checkout_products.dart';
import '../core/currency_text.dart';
import 'payment_methods.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/brand.dart';
import '../core/store.dart';
import '../core/strings.dart';
import '../main.dart' show money;

class CheckoutPreview extends ConsumerStatefulWidget {
  const CheckoutPreview({super.key});
  @override
  ConsumerState<CheckoutPreview> createState() => _CheckoutPreviewState();
}

class _CheckoutPreviewState extends ConsumerState<CheckoutPreview> {
  final scroll = ScrollController();
  void changeStage(int value) {
    setState(() => stage = value);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) scroll.jumpTo(0);
    });
  }

  final form = GlobalKey<FormState>();
  final fields = {
    for (final k in ['name', 'phone', 'neighborhood', 'street', 'instructions'])
      k: TextEditingController(),
  };
  String city = 'erbil';
  int stage = 0;
  @override
  void dispose() {
    scroll.dispose();
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = ref.watch(localeProvider), cart = ref.watch(cartProvider);
    final subtotal = cart.values.fold(0, (sum, e) => sum + e.$1.price * e.$2);
    final fee = city == 'duhok' ? 6000 : 5000;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(l, 'checkout')),
        backgroundColor: Colors.white,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.all(22),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xfff0e9ff),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.science_outlined, color: Brand.purple),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tr(l, 'checkoutDemoNotice'),
                        style: const TextStyle(
                          color: Brand.purple,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (cart.isEmpty) ...[
                Text(tr(l, 'empty')),
                TextButton(
                  onPressed: () => context.go('/'),
                  child: Text(tr(l, 'continueShopping')),
                ),
              ] else if (stage == 2) ...[
                const Icon(
                  Icons.check_circle_outline,
                  size: 72,
                  color: Color(0xff15803d),
                ),
                const SizedBox(height: 18),
                Text(
                  tr(l, 'previewComplete'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 27,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'ZE-DEMO',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Brand.purple,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                Text(tr(l, 'noOrderCreated'), textAlign: TextAlign.center),
                const SizedBox(height: 24),
                _total(l, subtotal, fee),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => context.go('/'),
                  child: Text(tr(l, 'continueShopping')),
                ),
              ] else ...[
                if (stage == 0) const CheckoutProducts(),
                Row(
                  children: [
                    _step('1', tr(l, 'deliveryDetails'), stage == 0),
                    const SizedBox(width: 18),
                    _step('2', tr(l, 'reviewOrder'), stage == 1),
                  ],
                ),
                const SizedBox(height: 24),
                if (stage == 0)
                  Form(
                    key: form,
                    child: Column(
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            fields['name']!.text = 'Sample customer';
                            fields['phone']!.text = '07500000000';
                            fields['neighborhood']!.text =
                                'Sample neighborhood';
                            fields['street']!.text =
                                'Sample street, building 1';
                          },
                          icon: const Icon(Icons.auto_fix_high_outlined),
                          label: Text(tr(l, 'useSampleDetails')),
                        ),
                        for (final k in fields.keys)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: TextFormField(
                              controller: fields[k],
                              maxLength: k == 'instructions' ? 300 : null,
                              keyboardType: k == 'phone'
                                  ? TextInputType.phone
                                  : TextInputType.text,
                              decoration: InputDecoration(labelText: tr(l, k)),
                              validator: (value) {
                                if (k == 'instructions') return null;
                                final text = (value ?? '').trim();
                                if (text.length < 2) return tr(l, 'required');
                                if (k == 'phone' &&
                                    !RegExp(r'^\+?[0-9]{10,15}$').hasMatch(
                                      text.replaceAll(RegExp(r'[\s\-()]'), ''),
                                    )) {
                                  return tr(l, 'invalidPhone');
                                }
                                return null;
                              },
                            ),
                          ),
                        DropdownButtonFormField<String>(
                          initialValue: city,
                          decoration: InputDecoration(labelText: tr(l, 'zone')),
                          items: [
                            for (final value in [
                              'erbil',
                              'sulaymaniyah',
                              'duhok',
                            ])
                              DropdownMenuItem(
                                value: value,
                                child: Text(tr(l, value)),
                              ),
                          ],
                          onChanged: (v) => setState(() => city = v!),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Brand.border),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fields['name']!.text,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(fields['phone']!.text),
                        Text(
                          '${tr(l, city)} · ${fields['neighborhood']!.text}',
                        ),
                        Text(fields['street']!.text),
                        if (fields['instructions']!.text.isNotEmpty)
                          Text(fields['instructions']!.text),
                        TextButton(
                          onPressed: () => changeStage(0),
                          child: Text(tr(l, 'editDetails')),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                Text(
                  tr(l, 'orderSummary'),
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                for (final e in cart.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text('${e.$2} × ${localized(e.$1.name, l)}'),
                        ),
                        const SizedBox(width: 16),
                        CurrencyText(
                          money(e.$1.price * e.$2, l),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                _total(l, subtotal, fee),
                const SizedBox(height: 18),
                PaymentMethods(language: l),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    if (stage == 0) {
                      if (form.currentState!.validate()) {
                        changeStage(1);
                      }
                    } else {
                      FocusScope.of(context).unfocus();
                      changeStage(2);
                    }
                  },
                  child: Text(
                    tr(l, stage == 0 ? 'reviewOrder' : 'previewConfirm'),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  tr(l, 'demoPrivacy'),
                  style: const TextStyle(color: Brand.muted, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _step(String n, String title, bool active) => Expanded(
    child: Row(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: active ? Brand.purple : const Color(0xffe9e3f3),
          child: Text(
            n,
            style: TextStyle(
              color: active ? Colors.white : Brand.muted,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontWeight: active ? FontWeight.w800 : FontWeight.w500,
              fontSize: 12,
              color: active ? Brand.purple : Brand.muted,
            ),
          ),
        ),
      ],
    ),
  );
  Widget _total(String l, int subtotal, int fee) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: Brand.border),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        _line(tr(l, 'subtotal'), money(subtotal, l)),
        const SizedBox(height: 12),
        _line(tr(l, 'deliveryFee'), money(fee, l)),
        const Divider(height: 28),
        _line(tr(l, 'total'), money(subtotal + fee, l), bold: true),
      ],
    ),
  );
  Widget _line(String title, String value, {bool bold = false}) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
      const SizedBox(width: 16),
      Flexible(
        child: CurrencyText(
          value,
          style: TextStyle(
            fontSize: bold ? 20 : 14,
            color: bold ? Brand.purple : Brand.ink,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ],
  );
}
