import 'checkout_review_list.dart';
import 'checkout_products.dart';
import '../core/currency_text.dart';
import 'delivery_phone_fields.dart';
import 'verify_buyer_phone.dart';
import 'buyer_auth.dart';
import 'payment_methods.dart';
import 'dart:math';

import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/store.dart';
import '../core/app_theme.dart';

import '../core/strings.dart';

import '../main.dart' show money, reportError;

import 'checkout_preview.dart';
import 'order_receipt.dart';

String requestKey() {
  final r = Random.secure();

  final b = List<int>.generate(16, (_) => r.nextInt(256));

  b[6] = (b[6] & 15) | 64;

  b[8] = (b[8] & 63) | 128;

  final h = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();

  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutState();
}

class _CheckoutState extends ConsumerState<CheckoutScreen> {
  final form = GlobalKey<FormState>();

  final fields = {
    for (final k in [
      'name',

      'phone',

      'neighborhood',

      'street',

      'instructions',

      'coupon',
    ])
      k: TextEditingController(),
  };

  List<String> extraPhones = [];
  String? zone, addressId, key;

  List<Json>? pendingLines;

  String? pendingCoupon;

  bool busy = false;

  bool loadingAddresses = true;

  bool addressLoadFailed = false;

  List<Json> savedAddresses = [];

  String? selectedAddress;

  void chooseAddress(String? id) {
    selectedAddress = id;

    addressId = id;

    zone = id == null
        ? null
        : savedAddresses.firstWhere((a) => a['id'] == id)['zone_id'] as String;
  }

  Future<void> loadAddresses() async {
    setState(() {
      loadingAddresses = true;

      addressLoadFailed = false;
    });

    try {
      final user = db.auth.currentUser;

      final rows = user == null
          ? <Json>[]
          : List<Json>.from(
              await db
                  .from('addresses')
                  .select('*,delivery_zones(*)')
                  .eq('user_id', user.id)
                  .order('is_default', ascending: false),
            );

      if (!mounted) return;

      setState(() {
        savedAddresses = rows;
        if (fields['phone']!.text.isEmpty) {
          fields['phone']!.text = normalizeBuyerPhone(user?.phone ?? '');
        }

        if (pendingLines == null) {
          final available = rows
              .where((a) => a['delivery_zones']?['active'] == true)
              .toList();

          chooseAddress(
            available.isEmpty ? null : available.first['id'] as String,
          );
        }
      });
    } catch (_) {
      if (mounted) setState(() => addressLoadFailed = true);
    } finally {
      if (mounted) setState(() => loadingAddresses = false);
    }
  }

  Json? order;

  Json? quote;

  String get pendingStorageKey =>
      'checkout:${db.auth.currentUser?.id ?? 'guest'}';

  @override
  void initState() {
    super.initState();

    if (!ref.read(demoModeProvider)) _initialize();
  }

  Future<void> _initialize() async {
    await _restore();

    if (mounted) await loadAddresses();
  }

  Future<void> _restore() async {
    final saved = await preferences.getString(pendingStorageKey);

    if (saved == null || !mounted) return;

    try {
      final value = jsonDecode(saved) as Json;

      setState(() {
        key = value['key'] as String;

        addressId = value['address'] as String;

        pendingLines = (value['lines'] as List<dynamic>).cast<Json>();

        pendingCoupon = value['coupon'] as String;

        zone = value['zone'] as String;

        quote = value['quote'] as Json?;
      });
    } catch (_) {
      await preferences.remove(pendingStorageKey);
    }
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }

    super.dispose();
  }

  Future<void> submit(String l) async {
    if (busy || loadingAddresses || addressLoadFailed) return;

    if (pendingLines == null &&
        (!form.currentState!.validate() || zone == null)) {
      return;
    }

    final cart = ref.read(cartProvider);

    if (cart.isEmpty && pendingLines == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr(l, 'checkoutEmpty'))));
      return;
    }

    setState(() => busy = true);

    try {
      // Freeze the payload and key before sending. A network retry reuses both.

      if (addressId == null) {
        final a = await db.rpc<String>(
          'save_customer_address',

          params: {
            'p_data': {
              'full_name': fields['name']!.text.trim(),

              'phone': fields['phone']!.text.replaceAll(
                RegExp(r'[\s\-()]'),

                '',
              ),

              'zone_id': zone,

              'neighborhood': fields['neighborhood']!.text.trim(),

              'street': fields['street']!.text.trim(),

              'instructions': deliveryInstructions(
                fields['instructions']!.text.trim(),
                extraPhones,
              ),

              'kind': 'homeAddress',
            },
          },
        );

        addressId = a;
      }

      key ??= requestKey();

      pendingLines ??= cart.values
          .map(
            (e) => <String, dynamic>{
              'variant_id': e.$1.variantId,

              'quantity': e.$2,
            },
          )
          .toList();

      pendingCoupon ??= fields['coupon']!.text.trim().toUpperCase();

      if (quote == null) {
        final result = await db
            .rpc<Json>(
              'checkout_quote',
              params: {
                'p_address': addressId,
                'p_lines': pendingLines,
                'p_coupon': pendingCoupon,
              },
            )
            .timeout(const Duration(seconds: 25));

        if (mounted) setState(() => quote = result);

        return;
      }

      await preferences.setString(
        pendingStorageKey,

        jsonEncode({
          'key': key,

          'address': addressId,

          'lines': pendingLines,

          'coupon': pendingCoupon,

          'zone': zone,

          'quote': quote,
        }),
      );

      final result = await db
          .rpc<Json>(
            'reviewed_checkout',

            params: {
              'p_key': key,

              'p_address': addressId,

              'p_lines': pendingLines,

              'p_coupon': pendingCoupon,

              'p_quote': quote,
            },
          )
          .timeout(const Duration(seconds: 25));

      order = result;

      await preferences.remove(pendingStorageKey);

      await ref.read(cartProvider.notifier).clear();

      ref.invalidate(ordersProvider);
    } on PostgrestException catch (error) {
      debugPrint('Checkout server error [${error.code}]: ${error.message}');
      await preferences.remove(pendingStorageKey);

      key = null;

      addressId = selectedAddress;

      pendingLines = null;

      pendingCoupon = null;

      quote = null;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.message.contains('details changed')
                  ? tr(l, 'reviewChanged')
                  : error.message.contains('Coupon already used')
                  ? tr(l, 'couponAlreadyUsed')
                  : error.message.contains('Coupon usage limit')
                  ? tr(l, 'couponLimitReached')
                  : error.message.toLowerCase().contains('coupon')
                  ? tr(l, 'couponInvalid')
                  : '${tr(l, 'error')} (${error.code ?? 'checkout'}): ${error.message}',
            ),
          ),
        );
      }
    } catch (error, stack) {
      debugPrint('Checkout failure: $error\n$stack');
      if (mounted) reportError(context, l);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = ref.watch(localeProvider);

    if (ref.watch(demoModeProvider)) return const CheckoutPreview();

    ref.listen(sessionProvider, (previous, next) {
      final before = previous?.value?.session?.user.id;

      final after = next.value?.session?.user.id;

      if (before != after) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;

          key = null;
          addressId = null;
          selectedAddress = null;

          pendingLines = null;
          pendingCoupon = null;
          zone = null;
          quote = null;

          savedAddresses = [];

          for (final field in fields.values) {
            field.clear();
          }

          _initialize();
        });
      }
    });

    ref.watch(sessionProvider);
    if (db.auth.currentUser == null) return const BuyerAuthScreen();

    if (db.auth.currentUser?.phoneConfirmedAt == null ||
        (db.auth.currentUser?.phone ?? '').isEmpty) {
      return VerifyBuyerPhone(
        onVerified: () {
          setState(() {});
        },
      );
    }
    if (order != null) {
      final receiptStatus = order!['status'] as String? ?? 'placed';
      return Scaffold(
        appBar: AppBar(title: Text(tr(l, receiptStatus))),

        body: ContentList(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Icon(
                receiptStatus == 'cancelled'
                    ? Icons.cancel_outlined
                    : Icons.check_circle,
                color: Theme.of(context).colorScheme.primary,
                size: 64,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              tr(l, receiptStatus),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),
            OrderReceipt(
              order: {...?quote, ...order!, 'status': receiptStatus},
              language: l,
              onCancelled: () =>
                  setState(() => order = {...order!, 'status': 'cancelled'}),
            ),
            FilledButton(
              onPressed: () => context.go('/account'),
              child: Text(tr(l, 'orders')),
            ),
            TextButton(
              onPressed: () => context.go('/'),
              child: Text(tr(l, 'browseProducts')),
            ),
          ],
        ),
      );
    }

    if (pendingLines == null &&
        !loadingAddresses &&
        ref.watch(cartProvider).isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(tr(l, 'checkout'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.shopping_bag_outlined, size: 64),
                const SizedBox(height: 16),
                Text(tr(l, 'checkoutEmpty'), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => context.go('/'),
                  child: Text(tr(l, 'browseProducts')),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (quote != null) {
      return Scaffold(
        appBar: AppBar(title: Text(tr(l, 'reviewOrder'))),

        body: ContentList(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              tr(l, 'savedAddresses'),
              style: Theme.of(context).textTheme.titleLarge,
            ),

            Text(
              '${quote!['address']['full_name']} - ${quote!['address']['phone']}\n${quote!['address']['city']} - ${quote!['address']['neighborhood']} - ${quote!['address']['street']}',
            ),

            const SizedBox(height: 12),

            for (final item in (quote!['items'] as List))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  localized(item['name'], l),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                subtitle: CurrencyText(
                  '${item['quantity']} × ${money((item['unit_price'] as num).toInt(), l)}',
                ),

                trailing: CurrencyText(
                  money((item['total'] as num).toInt(), l),
                ),
              ),

            if ((pendingCoupon ?? '').isNotEmpty &&
                (quote!['discount'] as num) > 0)
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${tr(l, 'couponApplied')}: $pendingCoupon',
                    style: const TextStyle(
                      color: Color(0xff237345),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${((quote!['discount'] as num) * 100 / (quote!['subtotal'] as num)).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}%',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  CurrencyText(
                    '−${money((quote!['discount'] as num).toInt(), l)}',
                    style: const TextStyle(
                      color: Color(0xffb42318),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            const Divider(),

            for (final row in [
              ('subtotal', 'subtotal'),
              ('discount', 'discount'),
              ('deliveryFee', 'delivery_fee'),
              ('total', 'total'),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr(l, row.$1),
                        style: TextStyle(
                          fontSize: row.$1 == 'total' ? 16 : 13,
                          fontWeight: row.$1 == 'total'
                              ? FontWeight.w800
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: CurrencyText(
                        '${row.$1 == 'discount' && (quote!['discount'] as num) > 0 ? '−' : ''}${money((quote![row.$2] as num).toInt(), l)}',
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: row.$1 == 'total' ? 17 : 13,
                          color:
                              row.$1 == 'discount' &&
                                  (quote!['discount'] as num) > 0
                              ? const Color(0xffb42318)
                              : null,
                          fontWeight: row.$1 == 'total'
                              ? FontWeight.w900
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            Text(tr(l, 'cod')),
            const SizedBox(height: 12),
            Text(tr(l, 'returnInfo')),

            const SizedBox(height: 12),

            FilledButton(
              onPressed: busy ? null : () => submit(l),
              child: busy
                  ? const CircularProgressIndicator()
                  : Text(tr(l, 'confirm')),
            ),

            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF15803D),
              ),
              onPressed: busy
                  ? null
                  : () async {
                      await preferences.remove(pendingStorageKey);

                      if (!mounted) return;

                      setState(() {
                        quote = null;
                        key = null;
                        pendingLines = null;
                        pendingCoupon = null;
                        addressId = selectedAddress;
                      });
                    },
              child: Text(tr(l, 'editOrder')),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(tr(l, 'checkout'))),

      body: Form(
        key: form,

        child: CheckoutReviewList(
          action: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
            ),
            onPressed: busy || loadingAddresses || addressLoadFailed
                ? null
                : () => submit(l),

            child: busy
                ? const SizedBox(
                    width: 24,

                    height: 24,

                    child: CircularProgressIndicator(),
                  )
                : Text(tr(l, 'reviewOrder')),
          ),

          children: [
            if (pendingLines == null)
              CheckoutProducts(
                enabled: !busy,
                onBusy: (value) {
                  if (mounted) setState(() => busy = value);
                },
              ),
            if (loadingAddresses) const LinearProgressIndicator(),

            if (addressLoadFailed)
              TextButton(onPressed: loadAddresses, child: Text(tr(l, 'retry'))),

            if (!loadingAddresses && !addressLoadFailed && pendingLines == null)
              DropdownButtonFormField<String>(
                initialValue: selectedAddress ?? 'new',

                isExpanded: true,

                decoration: InputDecoration(labelText: tr(l, 'savedAddresses')),

                items: [
                  for (final a in savedAddresses.where(
                    (a) => a['delivery_zones']?['active'] == true,
                  ))
                    DropdownMenuItem(
                      value: a['id'] as String,

                      child: Text(
                        '${a['full_name']}  -  ${a['street']}${a['is_default'] == true ? '  -  ${tr(l, 'defaultAddress')}' : ''}',

                        overflow: TextOverflow.ellipsis,
                      ),
                    ),

                  DropdownMenuItem(
                    value: 'new',

                    child: Text(tr(l, 'newCheckoutAddress')),
                  ),
                ],

                onChanged: busy
                    ? null
                    : (id) => setState(
                        () => chooseAddress(id == 'new' ? null : id),
                      ),
              ),

            if (selectedAddress != null && pendingLines == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),

                child: Text(
                  savedAddresses
                      .where((a) => a['id'] == selectedAddress)
                      .map(
                        (a) =>
                            '${a['full_name']}  -  ${a['phone']}\n${a['neighborhood']}  -  ${a['street']}',
                      )
                      .join(),
                ),
              ),

            for (final k
                in [
                  'name',

                  'phone',

                  'neighborhood',

                  'street',

                  'instructions',

                  'coupon',
                ].where(
                  (k) =>
                      k == 'coupon' ||
                      (selectedAddress == null && pendingLines == null),
                ))
              if (k == 'phone')
                DeliveryPhoneFields(
                  primary: fields[k]!,
                  primaryReadOnly:
                      (db.auth.currentUser?.phone ?? '').isNotEmpty,
                  language: l,
                  initial: extraPhones,
                  enabled: !busy,
                  onChanged: (v) => extraPhones = v,
                )
              else
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),

                  child: TextFormField(
                    controller: fields[k],

                    enabled: !busy && pendingLines == null,

                    keyboardType: k == 'phone'
                        ? TextInputType.phone
                        : TextInputType.text,

                    decoration: InputDecoration(
                      labelText: tr(l, k),
                      helperText: k == 'coupon'
                          ? tr(l, 'couponReviewHint')
                          : null,
                      helperMaxLines: 3,
                    ),
                    textCapitalization: k == 'coupon'
                        ? TextCapitalization.characters
                        : TextCapitalization.none,

                    validator: (v) {
                      if (['instructions', 'coupon'].contains(k)) {
                        return null;
                      }

                      final s = (v ?? '').trim();

                      if (s.length < 2) return tr(l, 'required');

                      if (k == 'phone' &&
                          !RegExp(
                            r'^\+?[0-9]{10,15}$',
                          ).hasMatch(s.replaceAll(RegExp(r'[\s\-()]'), ''))) {
                        return tr(l, 'required');
                      }

                      return null;
                    },
                  ),
                ),

            ref
                .watch(zonesProvider)
                .when(
                  data: (zones) => DropdownButtonFormField<String>(
                    key: ValueKey(zone),

                    initialValue: zones.any((z) => z['id'] == zone)
                        ? zone
                        : null,

                    isExpanded: true,

                    decoration: InputDecoration(labelText: tr(l, 'zone')),

                    items: [
                      for (final z in zones)
                        DropdownMenuItem(
                          value: z['id'] as String,

                          child: CurrencyText(
                            '${z['governorate']}  -  ${z['city']}  -  ${money((z['fee'] as num).toInt(), l)}',
                          ),
                        ),
                    ],

                    onChanged:
                        busy || pendingLines != null || selectedAddress != null
                        ? null
                        : (v) => setState(() => zone = v),

                    validator: (v) => pendingLines == null && v == null
                        ? tr(l, 'required')
                        : null,
                  ),

                  loading: () => const LinearProgressIndicator(),

                  error: (e, s) => TextButton(
                    onPressed: () => ref.invalidate(zonesProvider),

                    child: Text(tr(l, 'retry')),
                  ),
                ),

            const SizedBox(height: 16),

            PaymentMethods(language: l),

            Text(tr(l, 'reviewTotal')),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
