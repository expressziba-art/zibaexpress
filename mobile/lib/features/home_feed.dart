import 'shop_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/appearance.dart';
import '../core/catalog_layout.dart';
import '../core/feedback_widgets.dart';
import '../core/store.dart';
import 'ad_carousel.dart';
import 'storefront.dart' show ProductCard;

/// A single virtualized viewport. Pages stay subscribed while this feed is open,
/// so loading another page never discards earlier cards or their scroll offset.
class HomeFeed extends ConsumerStatefulWidget {
  final Query query;
  final Widget header, search, heading;
  final Widget? suggestions;
  final Widget Function() empty;
  final String language;
  final bool showBanner;
  final ValueChanged<String?> onOpenBanner;
  final VoidCallback onOffers;
  final ValueChanged<double>? onHeaderProgress;
  final double? headerProgress;
  const HomeFeed({
    super.key,
    required this.query,
    required this.header,
    required this.search,
    required this.heading,
    required this.empty,
    required this.language,
    required this.showBanner,
    required this.onOpenBanner,
    required this.onOffers,
    this.suggestions,
    this.onHeaderProgress,
    this.headerProgress,
  });
  @override
  ConsumerState<HomeFeed> createState() => _HomeFeedState();
}

class _HomeFeedState extends ConsumerState<HomeFeed> {
  double? headerProgress;
  void reportHeaderProgress(double value) {
    if (headerProgress == value) return;
    headerProgress = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && headerProgress == value) {
        widget.onHeaderProgress?.call(value);
      }
    });
  }

  final scroll = ScrollController();
  int pages = 1;
  bool canLoad = false;
  Query atPage(int page) => Query(
    search: widget.query.search,
    category: widget.query.category,
    sort: widget.query.sort,
    condition: widget.query.condition,
    available: widget.query.available,
    minPrice: widget.query.minPrice,
    maxPrice: widget.query.maxPrice,
    page: page,
  );
  @override
  void initState() {
    super.initState();
    scroll.addListener(loadNearEnd);
  }

  void loadNearEnd() {
    if (mounted &&
        canLoad &&
        scroll.hasClients &&
        scroll.position.extentAfter < 650) {
      canLoad = false;
      setState(() => pages++);
    }
  }

  @override
  void didUpdateWidget(covariant HomeFeed old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) {
      pages = 1;
      canLoad = false;
      if (scroll.hasClients) scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    setState(() {
      pages = 1;
      canLoad = false;
    });
    ref.invalidate(catalogProvider);
    ref.invalidate(bannersProvider);
    await ref.read(catalogProvider(atPage(0)).future);
  }

  @override
  Widget build(BuildContext context) {
    final batches = [
      for (var i = 0; i < pages; i++) ref.watch(catalogProvider(atPage(i))),
    ];
    final items = <Product>[];
    final ids = <String>{};
    for (final batch in batches) {
      for (final item in batch.value ?? <Product>[]) {
        if (ids.add(item.id)) items.add(item);
      }
    }
    final last = batches.last;
    canLoad = !last.isLoading && !last.hasError && last.value?.length == 20;
    WidgetsBinding.instance.addPostFrameCallback((_) => loadNearEnd());
    final searchHeight =
        58.0 +
        (MediaQuery.textScalerOf(context).scale(16) - 16).clamp(
          0,
          double.infinity,
        );
    final gutter = MediaQuery.sizeOf(context).width >= 760 ? 20.0 : 8.0;
    final palette = AppPalette.of(context);
    return RefreshIndicator(
      onRefresh: refresh,
      child: CustomScrollView(
        key: const PageStorageKey('home-product-feed'),
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            floating: true,
            delegate: _ShopHeader(
              header: widget.header,
              search: widget.search,
              searchHeight: searchHeight,
              color: palette.bar,
              onProgress: reportHeaderProgress,
              progress: widget.headerProgress,
            ),
          ),
          if (widget.suggestions != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                child: widget.suggestions,
              ),
            ),
          if (widget.query.search.trim().isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                child: ShopSearchResults(
                  term: widget.query.search,
                  language: widget.language,
                ),
              ),
            ),
          if (widget.showBanner)
            SliverToBoxAdapter(
              child: ref
                  .watch(bannersProvider)
                  .when(
                    skipLoadingOnRefresh: true,
                    skipError: true,
                    data: (rows) => AdCarousel(
                      banners: rows,
                      language: widget.language,
                      edgeToEdge: true,
                      onOpen: widget.onOpenBanner,
                      onOffers: widget.onOffers,
                    ),
                    loading: () => const SizedBox(
                      height: 164,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (_, _) => AdCarousel(
                      banners: const [],
                      language: widget.language,
                      edgeToEdge: true,
                      onOpen: widget.onOpenBanner,
                      onOffers: widget.onOffers,
                    ),
                  ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: widget.heading,
            ),
          ),
          if (items.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  final layout = CatalogLayout(
                    constraints.crossAxisExtent,
                    MediaQuery.textScalerOf(context),
                  );
                  return SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: layout.columns,
                      mainAxisExtent: layout.extent,
                      crossAxisSpacing: layout.gap,
                      mainAxisSpacing: layout.gap,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => ProductCard(
                        key: ValueKey(items[i].id),
                        product: items[i],
                        index: i,
                      ),
                      childCount: items.length,
                    ),
                  );
                },
              ),
            ),
          if (last.isLoading)
            const SliverToBoxAdapter(child: CatalogPlaceholder())
          else if (last.hasError)
            SliverToBoxAdapter(
              child: LoadFailure(
                language: widget.language,
                retry: () => ref.invalidate(catalogProvider(atPage(pages - 1))),
              ),
            )
          else if (items.isEmpty)
            SliverToBoxAdapter(child: widget.empty()),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

/// Flutter's floating header follows the drag continuously (no snap animation
/// or direction-triggered rebuilds). Search remains pinned at minimum extent.
class _ShopHeader extends SliverPersistentHeaderDelegate {
  final ValueChanged<double> onProgress;
  final double? progress;
  final Widget header, search;
  final double searchHeight;
  final Color color;
  _ShopHeader({
    required this.header,
    required this.search,
    required this.searchHeight,
    required this.color,
    required this.onProgress,
    this.progress,
  });
  @override
  double get minExtent => searchHeight;
  @override
  double get maxExtent => searchHeight + 48;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final visible = (48 - shrinkOffset).clamp(0.0, 48.0);
    final currentProgress = (shrinkOffset / 48).clamp(0.0, 1.0);
    onProgress(currentProgress);
    final searchBackground = Color.lerp(
      AppPalette.of(context).bar,
      Colors.white,
      progress ?? currentProgress,
    )!;
    return ColoredBox(
      color: color,
      child: Column(
        children: [
          ClipRect(
            child: SizedBox(
              height: visible,
              child: OverflowBox(
                alignment: Alignment.bottomCenter,
                minHeight: 48,
                maxHeight: 48,
                child: header,
              ),
            ),
          ),
          SizedBox(
            height: searchHeight,
            child: ColoredBox(
              color: searchBackground,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: search,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _ShopHeader old) => true;
}
