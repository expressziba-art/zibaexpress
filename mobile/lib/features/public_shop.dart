import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/appearance.dart';
import '../core/catalog_layout.dart';
import '../core/feedback_widgets.dart';
import '../core/store.dart';
import '../core/strings.dart';
import 'storefront.dart' show ProductCard;

final publicShopProvider = FutureProvider.autoDispose.family<Json?, String>(
  (ref, id) async =>
      db.from('public_shops').select().eq('id', id).maybeSingle(),
);
final shopProductsProvider = FutureProvider.autoDispose
    .family<List<Product>, (String, int)>((ref, key) async {
      final rows = await db.rpc<List<dynamic>>(
        'shop_products',
        params: {'p_shop': key.$1, 'p_page': key.$2},
      );
      return rows.cast<Json>().map(Product.fromJson).toList();
    });

class SellerAttribution extends ConsumerWidget {
  const SellerAttribution({super.key, required this.id});
  final String? id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(localeProvider);
    if (id == null) {
      return ListTile(
        leading: const Icon(Icons.storefront_outlined),
        title: Text("${tr(l, 'soldBy')} ZibaExpress"),
      );
    }
    return ref
        .watch(publicShopProvider(id!))
        .when(
          data: (shop) => shop == null
              ? Text(tr(l, 'shopUnavailable'))
              : Card(
                  child: ListTile(
                    leading: const Icon(Icons.storefront_outlined),
                    title: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: "${tr(l, 'soldBy')} "),
                        TextSpan(
                          text: shop['store_name'] as String,
                          style: const TextStyle(
                            color: Color(0xFF15803D),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ]),
                    ),
                    subtitle: Text(
                      shop['holiday_mode'] == true
                          ? (l == 'ar'
                                ? 'المتجر في عطلة مؤقتاً'
                                : l == 'ckb'
                                ? 'فرۆشگا لە پشوودایە'
                                : 'Store temporarily on holiday')
                          : tr(l, 'visitShop'),
                      style: shop['holiday_mode'] == true
                          ? null
                          : const TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/shop/$id'),
                  ),
                ),
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => LoadFailure(
            language: l,
            retry: () => ref.invalidate(publicShopProvider(id!)),
          ),
        );
  }
}

class PublicShop extends ConsumerStatefulWidget {
  const PublicShop({super.key, required this.id});
  final String id;
  @override
  ConsumerState<PublicShop> createState() => _PublicShopState();
}

class _PublicShopState extends ConsumerState<PublicShop> {
  int page = 0;
  @override
  Widget build(BuildContext context) {
    final l = ref.watch(localeProvider),
        profile = publicShopProvider(widget.id);
    final key = (widget.id, page);
    return Scaffold(
      appBar: AppBar(title: Text(tr(l, 'publicShop'))),
      body: SafeArea(
        child: ref
            .watch(profile)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => LoadFailure(
                language: l,
                retry: () => ref.invalidate(profile),
              ),
              data: (shop) {
                if (shop == null) {
                  return Center(child: Text(tr(l, 'shopUnavailable')));
                }
                final photo = shop['shop_banner_url'] as String,
                    about = shop['shop_description'] as String;
                final palette = AppPalette.of(context);
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final grid = CatalogLayout(
                          box.maxWidth - 24,
                          MediaQuery.textScalerOf(context),
                        );
                        return ListView(
                          key: PageStorageKey(key),
                          padding: const EdgeInsets.all(12),
                          children: [
                            if (shop['holiday_mode'] == true)
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(
                                    l == 'ar'
                                        ? 'المتجر في عطلة. الطلبات الجديدة متوقفة مؤقتاً.'
                                        : l == 'ckb'
                                        ? 'فرۆشگا لە پشوودایە. کڕینی نوێ ڕاگیراوە.'
                                        : 'This store is on holiday. New purchases are temporarily paused.',
                                  ),
                                ),
                              ),
                            if ('${shop['opening_hours'] ?? ''}'.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text('${shop['opening_hours']}'),
                              ),
                            Card(
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if ('${shop['shop_logo_url'] ?? ''}'
                                      .isNotEmpty)
                                    Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: ClipOval(
                                          child: Image.network(
                                            shop['shop_logo_url'] as String,
                                            width: 64,
                                            height: 64,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) =>
                                                const Icon(
                                                  Icons.storefront,
                                                  size: 48,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  Container(
                                    height: 120,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [palette.bar, palette.primary],
                                      ),
                                    ),
                                    child: photo.isEmpty
                                        ? const Icon(
                                            Icons.storefront_outlined,
                                            color: Colors.white,
                                            size: 48,
                                          )
                                        : Image.network(
                                            photo,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) =>
                                                const Icon(
                                                  Icons.storefront_outlined,
                                                  color: Colors.white,
                                                  size: 48,
                                                ),
                                          ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          shop['store_name'] as String,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleLarge,
                                        ),
                                        if (about.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 6,
                                            ),
                                            child: Text(about),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ref
                                .watch(shopProductsProvider(key))
                                .when(
                                  loading: () =>
                                      const LinearProgressIndicator(),
                                  error: (_, _) => LoadFailure(
                                    language: l,
                                    retry: () => ref.invalidate(
                                      shopProductsProvider(key),
                                    ),
                                  ),
                                  data: (items) => Column(
                                    children: [
                                      if (items.isEmpty)
                                        Padding(
                                          padding: const EdgeInsets.all(24),
                                          child: Text(tr(l, 'emptyShop')),
                                        ),
                                      GridView.builder(
                                        shrinkWrap: true,
                                        physics:
                                            const NeverScrollableScrollPhysics(),
                                        gridDelegate:
                                            SliverGridDelegateWithFixedCrossAxisCount(
                                              crossAxisCount: grid.columns,
                                              mainAxisExtent: grid.extent,
                                              crossAxisSpacing: grid.gap,
                                              mainAxisSpacing: grid.gap,
                                            ),
                                        itemCount: items.take(20).length,
                                        itemBuilder: (_, i) => ProductCard(
                                          product: items[i],
                                          index: i,
                                        ),
                                      ),
                                      if (page > 0 || items.length > 20)
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            IconButton(
                                              tooltip: MaterialLocalizations.of(
                                                context,
                                              ).previousPageTooltip,
                                              onPressed: page == 0
                                                  ? null
                                                  : () =>
                                                        setState(() => page--),
                                              icon: const Icon(
                                                Icons.chevron_left,
                                              ),
                                            ),
                                            Text('${page + 1}'),
                                            IconButton(
                                              tooltip: MaterialLocalizations.of(
                                                context,
                                              ).nextPageTooltip,
                                              onPressed: items.length <= 20
                                                  ? null
                                                  : () =>
                                                        setState(() => page++),
                                              icon: const Icon(
                                                Icons.chevron_right,
                                              ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ),
                          ],
                        );
                      },
                    ),
                  ),
                );
              },
            ),
      ),
    );
  }
}
