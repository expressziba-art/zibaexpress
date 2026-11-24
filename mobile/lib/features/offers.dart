import '../core/currency_text.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/store.dart';
import '../core/strings.dart';
import '../core/app_theme.dart';
import '../core/feedback_widgets.dart';
import '../main.dart' show money, ProductImage;

final customerOffersProvider = FutureProvider.autoDispose<Json>((ref) async {
  if (ref.watch(demoModeProvider)) {
    return {'codes': <Json>[], 'gifts': <Json>[]};
  }
  return Map<String, dynamic>.from(await db.rpc<Json>('customer_offers'));
});

class OffersScreen extends ConsumerStatefulWidget {
  const OffersScreen({super.key});
  @override
  ConsumerState<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends ConsumerState<OffersScreen>
    with WidgetsBindingObserver {
  Timer? refresh;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        ref.invalidate(customerOffersProvider);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(customerOffersProvider);
    }
  }

  @override
  void dispose() {
    refresh?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = ref.watch(localeProvider),
        offers = ref.watch(customerOffersProvider);
    String expiry(Json row) =>
        '${tr(l, 'offerEnds')} ${DateFormat.yMMMd(l == 'ckb' ? 'ar' : l).add_jm().format(DateTime.parse(row['ends_at'] as String).toLocal())}';
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(l, 'giftsAndOffers')),
        actions: [
          IconButton(
            tooltip: tr(l, 'refreshOffers'),
            onPressed: () => ref.invalidate(customerOffersProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: offers.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Center(
          child: LoadFailure(
            language: l,
            retry: () => ref.invalidate(customerOffersProvider),
          ),
        ),
        data: (data) {
          final codes = (data['codes'] as List).cast<Json>(),
              gifts = (data['gifts'] as List).cast<Json>();
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(customerOffersProvider);
              await ref.read(customerOffersProvider.future);
            },
            child: ContentList(
              maxWidth: 680,
              children: [
                Text(tr(l, 'offersIntro')),
                const SizedBox(height: 20),
                if (codes.isEmpty && gifts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 50),
                    child: Column(
                      children: [
                        Icon(
                          Icons.redeem_outlined,
                          size: 60,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(tr(l, 'noOffers'), textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                if (codes.isNotEmpty)
                  Text(
                    tr(l, 'discountCodes'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                for (final row in codes)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${row['percent']}% ${tr(l, 'offerOff')}',
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                          ),
                          const SizedBox(height: 6),
                          if (row['once_per_customer'] == true)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                tr(l, 'couponOncePerCustomer'),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          SelectableText(
                            row['code'] as String,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          CurrencyText(
                            (row['minimum'] as num) > 0
                                ? '${tr(l, 'offerMinimum')} ${money((row['minimum'] as num).toInt(), l)}'
                                : tr(l, 'offerNoMinimum'),
                          ),
                          Text(
                            tr(l, 'offerProductsOnly'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            expiry(row),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () async {
                              try {
                                await Clipboard.setData(
                                  ClipboardData(text: row['code'] as String),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(tr(l, 'offerCopied')),
                                    ),
                                  );
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(tr(l, 'offerCopyFailed')),
                                    ),
                                  );
                                }
                              }
                            },
                            icon: const Icon(Icons.copy_outlined, size: 18),
                            label: Text(tr(l, 'copyCode')),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (gifts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    tr(l, 'availableGifts'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
                for (final row in gifts)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (row['image_url'] is String &&
                            (row['image_url'] as String).isNotEmpty)
                          SizedBox(
                            height: 160,
                            child: ProductImage(
                              url: row['image_url'] as String,
                              fit: BoxFit.cover,
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                localized(row['title'], l),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 8),
                              Text(localized(row['description'], l)),
                              const SizedBox(height: 12),
                              Text(
                                expiry(row),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
