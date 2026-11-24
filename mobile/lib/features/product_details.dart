import 'buyer_header.dart';
import '../core/currency_text.dart';
import '../core/appearance.dart';
import 'package:flutter/services.dart';
import 'favorite_button.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/brand.dart';
import '../core/feedback_widgets.dart';
import '../core/store.dart';
import '../core/strings.dart';
import '../main.dart' show detailProvider, money, reportError;
import 'storefront.dart' show ProductVisual;
import 'product_gallery.dart';
import 'public_shop.dart';
import 'verified_reviews.dart';
import 'buyer_questions.dart';
import 'product_delivery_quote.dart';

class ProductScreen extends ConsumerStatefulWidget {
  final String id;
  const ProductScreen({super.key, required this.id});
  @override
  ConsumerState<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends ConsumerState<ProductScreen> {
  String? variant;
  int quantity = 1;
  bool adding = false;
  Future<void> purchase(Product p, String l, {bool buy = false}) async {
    if (adding) return;
    setState(() => adding = true);
    try {
      final current = ref.read(cartProvider)[p.variantId]?.$2 ?? 0;
      await ref
          .read(cartProvider.notifier)
          .change(p, buy ? max(current, quantity) : current + quantity);
      if (!mounted) return;
      if (buy) {
        context.push('/checkout');
      }
    } catch (_) {
      if (mounted) reportError(context, l);
    } finally {
      if (mounted) setState(() => adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = ref.watch(localeProvider);
    final cart = ref.watch(cartProvider);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 0,
        toolbarHeight: 48,
        backgroundColor: AppPalette.of(context).bar,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness:
              AppPalette.of(context).bar.computeLuminance() > .5
              ? Brightness.dark
              : Brightness.light,
          statusBarBrightness:
              AppPalette.of(context).bar.computeLuminance() > .5
              ? Brightness.light
              : Brightness.dark,
          systemStatusBarContrastEnforced: false,
        ),
        title: BuyerHeader(showBack: true, onCart: () => context.go('/?tab=2')),
      ),
      body: ref
          .watch(detailProvider(widget.id))
          .when(
            data: (data) {
              final variants = (data['product_variants'] as List<dynamic>)
                  .cast<Json>();
              if (variants.isEmpty) {
                return Center(child: Text(tr(l, 'unavailable')));
              }
              final selected = variants.firstWhere(
                (v) => v['id'] == variant,
                orElse: () => variants.first,
              );
              final p = Product.fromJson({
                ...data,
                ...selected,
                'id': data['id'],
                'variant_id': selected['id'],
              });
              final existing = cart[p.variantId]?.$2 ?? 0;
              final remaining = max(0, min(p.stock, 99) - existing);
              final allowed = remaining >= quantity && quantity > 0;
              final gallery =
                  List<Json>.from(
                    ((data['product_images'] ?? <dynamic>[]) as List<dynamic>)
                        .cast<Json>(),
                  )..sort(
                    (a, b) => ((a['position'] as num?) ?? 0).compareTo(
                      (b['position'] as num?) ?? 0,
                    ),
                  );
              final images = {
                if (p.image.isNotEmpty) p.image,
                ...gallery.map((e) => e['url'] as String),
              }.toList();

              final specs =
                  (data['specifications'] ?? <String, dynamic>{}) as Json;
              return Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(12),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1000),
                          child: LayoutBuilder(
                            builder: (c, size) {
                              final wide = size.maxWidth > 760;
                              final gallery = Column(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(18),
                                    child: ColoredBox(
                                      color: Colors.white,
                                      child: SizedBox(
                                        height:
                                            (wide
                                                ? (size.maxWidth - 34) / 2
                                                : size.maxWidth) +
                                            (images.length > 1 ? 64 : 0),
                                        child: Stack(
                                          children: [
                                            Positioned.fill(
                                              child: images.isEmpty
                                                  ? ProductVisual(product: p)
                                                  : ProductGallery(
                                                      key: ValueKey(
                                                        images.join('|'),
                                                      ),
                                                      images: images,
                                                      language: l,
                                                    ),
                                            ),
                                            PositionedDirectional(
                                              end: 12,
                                              top: 12,
                                              child: FavoriteButton(
                                                iconSize: 14,
                                                productId: p.id,
                                                productName: localized(
                                                  p.name,
                                                  l,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (images.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        tr(l, 'swipeZoom'),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Brand.muted,
                                        ),
                                      ),
                                    ),
                                ],
                              );
                              final details = Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (p.categoryName != null)
                                    Text(
                                      localized(p.categoryName, l),
                                      style: TextStyle(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  if (p.categoryName != null)
                                    const SizedBox(height: 3),
                                  Text(
                                    localized(p.name, l),
                                    style: TextStyle(
                                      fontSize: wide ? 25 : 21,
                                      height: 1.35,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -.6,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      CurrencyText(
                                        money(p.price, l),
                                        style: const TextStyle(
                                          fontSize: 21,
                                          fontWeight: FontWeight.w900,
                                          color: Brand.ink,
                                        ),
                                      ),
                                      if (p.original != null &&
                                          p.original! > p.price)
                                        CurrencyText(
                                          money(p.original!, l),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Brand.muted,
                                            decorationThickness: 1.5,
                                            decoration:
                                                TextDecoration.lineThrough,
                                          ),
                                        ),
                                      if (p.original != null &&
                                          p.original! > p.price)
                                        Chip(
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          backgroundColor: const Color(
                                            0xffffece8,
                                          ),
                                          side: BorderSide.none,
                                          label: Text(
                                            '−${((p.original! - p.price) * 100 / p.original!).round()}%',
                                            style: const TextStyle(
                                              color: Color(0xffa12c1c),
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    tr(
                                      l,
                                      p.stock > 0 ? 'inStock' : 'unavailable',
                                    ),
                                    style: TextStyle(
                                      color: p.stock > 0
                                          ? const Color(0xff15803d)
                                          : Brand.muted,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (variants.length > 1 ||
                                      p.attributes.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Text(
                                      tr(l, 'chooseOption'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        for (final v in variants)
                                          ChoiceChip(
                                            visualDensity:
                                                VisualDensity.compact,
                                            labelStyle: const TextStyle(
                                              fontSize: 12,
                                            ),
                                            label: Text(
                                              '${productOptionLabel(v['attributes'] as Json, l)}${(v['stock'] as num).toInt() == 0 ? ' · ${tr(l, 'unavailable')}' : ''}',
                                            ),
                                            selected: v['id'] == selected['id'],
                                            onSelected: (v['stock'] as num) <= 0
                                                ? null
                                                : (_) => setState(() {
                                                    variant = v['id'] as String;
                                                    quantity = 1;
                                                  }),
                                          ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          tr(l, 'quantity'),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: tr(l, 'decrease'),
                                        onPressed: quantity > 1
                                            ? () => setState(() => quantity--)
                                            : null,
                                        icon: const Icon(
                                          Icons.remove_circle_outline,
                                        ),
                                      ),
                                      Text(
                                        '$quantity',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: tr(l, 'increase'),
                                        onPressed: quantity < remaining
                                            ? () => setState(() => quantity++)
                                            : null,
                                        icon: const Icon(
                                          Icons.add_circle_outline,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (remaining == 0 && existing > 0)
                                    Text(
                                      tr(l, 'stockInCart'),
                                      style: const TextStyle(
                                        color: Brand.muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  const Divider(height: 20),
                                  Text(
                                    tr(l, 'description'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    localized(p.description, l),
                                    style: const TextStyle(
                                      color: Brand.muted,
                                      height: 1.45,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (specs.isNotEmpty) ...[
                                    const SizedBox(height: 14),
                                    Text(
                                      tr(l, 'specifications'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    for (final entry in specs.entries)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 6,
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                entry.key,
                                                style: const TextStyle(
                                                  color: Brand.muted,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: Text(
                                                entry.value is Map
                                                    ? localized(entry.value, l)
                                                    : entry.value.toString(),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                  const SizedBox(height: 14),
                                  ProductReviews(
                                    key: ValueKey(p.id),
                                    product: p.id,
                                    language: l,
                                  ),
                                  SellerAttribution(
                                    id: data['seller_id'] as String?,
                                  ),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      border: Border.all(color: Brand.border),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Column(
                                      children: [
                                        _info(
                                          Icons.local_shipping_outlined,
                                          tr(l, 'deliveryInfo'),
                                        ),
                                        const SizedBox(height: 10),
                                        _info(
                                          Icons.payments_outlined,
                                          tr(l, 'cod'),
                                        ),
                                        const SizedBox(height: 10),
                                        _info(
                                          Icons.info_outline,
                                          tr(l, 'returnInfo'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                              return wide
                                  ? Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(child: gallery),
                                        const SizedBox(width: 34),
                                        Expanded(child: details),
                                      ],
                                    )
                                  : Column(
                                      children: [
                                        gallery,
                                        const SizedBox(height: 4),
                                        details,
                                      ],
                                    );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border: Border(top: BorderSide(color: Brand.border)),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1000),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const ProductDeliveryQuote(),
                              Row(
                                textDirection: TextDirection.ltr,
                                children: [
                                  BuyerQuestionLink(
                                    target: p.id,
                                    language: l,
                                    platform: data['seller_id'] == null,
                                    iconOnly: true,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(48, 44),
                                        textStyle: const TextStyle(
                                          fontSize: 13,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                      ),
                                      onPressed: !allowed || adding
                                          ? null
                                          : () => purchase(p, l),
                                      child: Text(
                                        tr(l, adding ? 'adding' : 'add'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(48, 44),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 13,
                                        ),
                                      ),
                                      onPressed: !allowed || adding
                                          ? null
                                          : () => purchase(p, l, buy: true),
                                      child: Text(
                                        tr(
                                          l,
                                          adding
                                              ? 'adding'
                                              : p.stock == 0
                                              ? 'unavailable'
                                              : 'buy',
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
            loading: () => const ProductDetailsPlaceholder(),
            error: (e, s) => Center(
              child: LoadFailure(
                language: l,
                retry: () => ref.invalidate(detailProvider(widget.id)),
              ),
            ),
          ),
    );
  }

  Widget _info(IconData icon, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: Theme.of(context).colorScheme.primary, size: 21),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(fontSize: 12, height: 1.4, color: Brand.muted),
        ),
      ),
    ],
  );
}

String productOptionLabel(Json attributes, String language) {
  const labels = {
    'color': ['Colour', 'اللون', 'ڕەنگ'],
    'colour': ['Colour', 'اللون', 'ڕەنگ'],
    'size': ['Size', 'المقاس', 'قەبارە'],
  };
  return attributes.entries
      .map((entry) {
        final label =
            labels[entry.key.toLowerCase()]?[language == 'ar'
                ? 1
                : language == 'ckb'
                ? 2
                : 0] ??
            entry.key;
        final value = entry.value is Map
            ? localized(entry.value, language)
            : entry.value.toString();
        return '$label: $value';
      })
      .join(' · ');
}
