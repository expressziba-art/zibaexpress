import 'verified_reviews.dart';
import 'buyer_header.dart';
import '../core/currency_text.dart';
import 'home_feed.dart';
import 'favorite_button.dart';
import '../core/catalog_layout.dart';
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:flutter/services.dart'
    show SystemNavigator, SystemUiOverlayStyle;
import '../core/search_history.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/brand.dart';
import '../core/appearance.dart';
import 'ad_carousel.dart';
import '../core/feedback_widgets.dart';
import '../core/store.dart';
import '../core/strings.dart';
import '../main.dart' show money, reportError, ProductImage;

class Shop extends ConsumerStatefulWidget {
  final String? initialCategory;
  final int initialTab;
  const Shop({super.key, this.initialTab = 0, this.initialCategory});
  @override
  ConsumerState<Shop> createState() => _ShopState();
}

class _ShopState extends ConsumerState<Shop> with WidgetsBindingObserver {
  Timer? bannerRefresh;
  Timer? exitWindow;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    bannerRefresh = Timer.periodic(const Duration(seconds: 15), (_) {
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          tab == 0 &&
          search.isEmpty &&
          (lifecycle == null || lifecycle == AppLifecycleState.resumed)) {
        ref.invalidate(bannersProvider);
      }
    });
    category = widget.initialCategory;
    tab = widget.initialTab.clamp(0, 3);
    searchFocus.addListener(() {
      restartSearchTimeout();
      if (mounted) setState(() {});
    });
    _loadSearches();
  }

  double homeHeaderProgress = 0;
  int tab = 0, page = 0;
  String search = '', sort = 'newest';
  String? category;
  bool available = false;
  String priceBand = 'anyPrice';
  String condition = 'anyCondition';
  void resetBrowse({bool keepSearch = false}) {
    debounce?.cancel();
    if (!keepSearch) searchController.clear();
    setState(() {
      search = searchController.text.trim();
      category = null;
      sort = 'newest';
      condition = 'anyCondition';
      available = false;
      priceBand = 'anyPrice';
      page = 0;
      if (tab != 1) tab = 0;
    });
  }

  final searchFocus = FocusNode();
  Timer? searchTimeout;
  void restartSearchTimeout() {
    searchTimeout?.cancel();
    if (searchFocus.hasFocus && searchController.text.isEmpty) {
      searchTimeout = Timer(const Duration(seconds: 5), () {
        if (searchFocus.hasFocus && searchController.text.isEmpty) {
          searchFocus.unfocus();
        }
      });
    }
  }

  List<String> recentSearches = [];
  Future<void> _loadSearches() async {
    try {
      final saved = await preferences.getStringList('recent_searches');
      if (mounted) setState(() => recentSearches = saved ?? []);
    } catch (_) {
      /* Search remains available if local storage fails. */
    }
  }

  Future<void> _saveSearches(List<String> values) async {
    setState(() => recentSearches = values);
    try {
      await preferences.setStringList('recent_searches', values);
    } catch (_) {}
  }

  void submitSearch(String value) {
    debounce?.cancel();
    final term = value.trim();
    searchController.text = term;
    setState(() {
      search = term;
      category = null;
      sort = 'newest';
      condition = 'anyCondition';
      priceBand = 'anyPrice';
      available = false;
      page = 0;
      tab = 0;
    });
    if (term.isNotEmpty) _saveSearches(rememberSearch(recentSearches, term));
    searchFocus.unfocus();
  }

  Timer? debounce;
  final searchController = TextEditingController();
  final scroll = ScrollController();
  final productAnchor = GlobalKey();
  @override
  void dispose() {
    exitWindow?.cancel();
    bannerRefresh?.cancel();
    searchTimeout?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    debounce?.cancel();
    searchFocus.dispose();
    searchController.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) exitWindow?.cancel();
    if (state == AppLifecycleState.resumed && mounted) {
      ref.invalidate(bannersProvider);
    }
  }

  void choose(String? id) {
    debounce?.cancel();
    searchController.clear();
    searchFocus.unfocus();
    setState(() {
      search = '';
      category = id;
      if (id == null) {
        sort = 'newest';
        condition = 'anyCondition';
        available = false;
        priceBand = 'anyPrice';
      }
      page = 0;
      tab = 1;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void changeTab(int i) {
    exitWindow?.cancel();
    debounce?.cancel();
    searchFocus.unfocus();
    if (i == 4) {
      context.push('/account');
      return;
    }
    setState(() {
      tab = i;
      page = 0;
      if (i == 0) {
        searchController.clear();
        search = '';
        category = null;
        sort = 'newest';
        condition = 'anyCondition';
        available = false;
        priceBand = 'anyPrice';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final statusBackground = Color.lerp(
      AppPalette.of(context).bar,
      Colors.white,
      tab == 0 ? homeHeaderProgress : 0,
    )!;
    final l = ref.watch(localeProvider);
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final keyboardSearch =
        searchFocus.hasFocus && MediaQuery.viewInsetsOf(context).bottom > 0;
    final q = Query(
      search: search,
      category: category,
      sort: sort,
      condition: condition,
      page: page,
      available: available,
      maxPrice: priceBand == 'under25000'
          ? 25000
          : priceBand == 'under50000'
          ? 50000
          : null,
      minPrice: priceBand == 'over50000' ? 50000 : null,
    );
    final products = tab == 3
        ? ref.watch(favoriteCatalogProvider(page))
        : ref.watch(catalogProvider(q));
    final topBar = BuyerHeader(onCart: () => changeTab(2));
    return PopScope(
      canPop:
          tab == 0 &&
          (kIsWeb || defaultTargetPlatform != TargetPlatform.android),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (tab != 0) {
          changeTab(0);
          return;
        }
        if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
        if (exitWindow?.isActive == true) {
          exitWindow?.cancel();
          SystemNavigator.pop();
          return;
        }
        const window = Duration(seconds: 2);
        exitWindow = Timer(window, () {});
        ScaffoldMessenger.of(context)
          ..removeCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(tr(l, 'pressBackAgain')), duration: window),
          );
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: statusBackground.computeLuminance() > .5
              ? Brightness.dark
              : Brightness.light,
          statusBarBrightness: statusBackground.computeLuminance() > .5
              ? Brightness.light
              : Brightness.dark,
          systemStatusBarContrastEnforced: false,
        ),
        child: Scaffold(
          backgroundColor: statusBackground,
          appBar: tab == 0
              ? null
              : PreferredSize(
                  preferredSize: Size.fromHeight(
                    106 +
                        (MediaQuery.textScalerOf(context).scale(16) - 16).clamp(
                          0,
                          double.infinity,
                        ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      children: [
                        topBar,
                        Expanded(
                          child: Container(
                            color: AppPalette.of(context).canvas,
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1200,
                                ),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: wide ? 22 : 12,
                                  ),
                                  child: Row(
                                    children: [Expanded(child: _search(l))],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          bottomNavigationBar: keyboardSearch
              ? null
              : NavigationBarTheme(
                  data: NavigationBarThemeData(
                    labelTextStyle: WidgetStateProperty.resolveWith(
                      (states) => TextStyle(
                        color: AppPalette.of(context).onBar,
                        fontSize: 11,
                        fontWeight: states.contains(WidgetState.selected)
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  child: NavigationBar(
                    backgroundColor: AppPalette.of(context).bar,
                    surfaceTintColor: Colors.transparent,
                    indicatorColor: AppPalette.of(context).onBar,
                    selectedIndex: tab,
                    labelBehavior:
                        NavigationDestinationLabelBehavior.alwaysHide,
                    height: 54,
                    onDestinationSelected: changeTab,
                    destinations: [
                      for (final e in [
                        ('home', Icons.home_rounded),
                        ('categories', Icons.grid_view_rounded),
                        ('cart', Icons.shopping_bag_rounded),
                        ('favorites', Icons.favorite_rounded),
                        ('account', Icons.person_rounded),
                      ])
                        NavigationDestination(
                          icon: Icon(
                            e.$2,
                            size: 24,
                            color: AppPalette.of(
                              context,
                            ).onBar.withValues(alpha: .7),
                          ),
                          selectedIcon: Icon(
                            e.$2,
                            size: 26,
                            color: AppPalette.of(context).bar,
                          ),
                          label: tr(l, e.$1),
                        ),
                    ],
                  ),
                ),
          body: SafeArea(
            top: tab == 0,
            child: ColoredBox(
              color: AppPalette.of(context).canvas,
              child: tab == 0
                  ? HomeFeed(
                      headerProgress: homeHeaderProgress,
                      onHeaderProgress: (value) {
                        if (mounted && homeHeaderProgress != value) {
                          setState(() => homeHeaderProgress = value);
                        }
                      },
                      query: q,
                      header: topBar,
                      search: _search(l),
                      language: l,
                      suggestions: searchFocus.hasFocus
                          ? _searchSuggestions(l, products.value ?? [])
                          : null,
                      showBanner:
                          !searchFocus.hasFocus &&
                          search.isEmpty &&
                          searchController.text.isEmpty,
                      onOpenBanner: choose,
                      onOffers: () => context.push('/offers'),
                      heading: _catalogContents(l, q, products).first,
                      empty: () => Column(
                        children: _catalogContents(
                          l,
                          q,
                          const AsyncData([]),
                        ).skip(1).toList(),
                      ),
                    )
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1200),
                        child: tab == 2
                            ? _cart(l)
                            : tab == 1
                            ? _categoryBrowser(l, q, products, wide)
                            : RefreshIndicator(
                                onRefresh: () async {
                                  ref.invalidate(catalogProvider);
                                  ref.invalidate(favoriteCatalogProvider);
                                  ref.invalidate(bannersProvider);
                                },
                                child: ListView(
                                  key: PageStorageKey(
                                    'storefront-tab-$tab-page-$page',
                                  ),
                                  controller: scroll,
                                  padding: EdgeInsets.fromLTRB(
                                    wide ? 22 : 12,
                                    4,
                                    wide ? 22 : 12,
                                    keyboardSearch ? 0 : 32,
                                  ),
                                  children: [
                                    if (searchFocus.hasFocus)
                                      _searchSuggestions(
                                        l,
                                        products.value ?? [],
                                      ),
                                    if (tab == 0 &&
                                        !searchFocus.hasFocus &&
                                        search.isEmpty &&
                                        searchController.text.isEmpty) ...[
                                      ref
                                          .watch(bannersProvider)
                                          .when(
                                            skipLoadingOnRefresh: true,
                                            skipError: true,
                                            data: (b) => AdCarousel(
                                              banners: b,
                                              language: l,
                                              onOpen: choose,
                                              onOffers: () =>
                                                  context.push('/offers'),
                                            ),
                                            loading: () => const SizedBox(
                                              height: 164,
                                              child: Center(
                                                child:
                                                    CircularProgressIndicator(),
                                              ),
                                            ),
                                            error: (e, s) => AdCarousel(
                                              banners: const [],
                                              language: l,
                                              onOpen: choose,
                                              onOffers: () =>
                                                  context.push('/offers'),
                                            ),
                                          ),
                                      const SizedBox(height: 4),
                                    ],
                                    ..._catalogContents(l, q, products),
                                  ],
                                ),
                              ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  String _categoryTitle(String l) {
    for (final row in ref.watch(categoriesProvider).value ?? <Json>[]) {
      if (row['id'] == category) return localized(row['name'], l);
    }
    return tr(l, 'showAll');
  }

  Widget _categoryBrowser(
    String l,
    Query q,
    AsyncValue<List<Product>> products,
    bool wide,
  ) {
    return Row(
      textDirection: TextDirection.ltr,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: wide ? 180 : 94,
          child: ColoredBox(
            color: Colors.white,
            child: ref
                .watch(categoriesProvider)
                .when(
                  data: (rows) => ListView(
                    key: const PageStorageKey('category-sidebar-scroll'),
                    children: [
                      _categoryRailItem(l, null, tr(l, 'showAll')),
                      for (final row in rows)
                        _categoryRailItem(
                          l,
                          row['id'] as String,
                          localized(row['name'], l),
                        ),
                    ],
                  ),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, s) => Center(
                    child: IconButton(
                      tooltip: tr(l, 'retry'),
                      onPressed: () => ref.invalidate(categoriesProvider),
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                ),
          ),
        ),
        const VerticalDivider(width: 1, thickness: 1, color: Brand.border),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(catalogProvider(q));
              await ref.read(catalogProvider(q).future);
            },
            child: ListView(
              key: PageStorageKey('category-$category-page-$page'),
              controller: scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(wide ? 16 : 8, 4, wide ? 16 : 8, 24),
              children: [
                if (searchFocus.hasFocus)
                  _searchSuggestions(l, products.value ?? []),
                ..._catalogContents(l, q, products),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _categoryRailItem(String l, String? id, String label) {
    final selected = category == id;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? Colors.white : Colors.transparent,
        child: InkWell(
          key: ValueKey('category-rail-${id ?? "all"}'),
          onTap: () => choose(id),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: selected
                      ? Theme.of(context).colorScheme.primary
                      : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
            child: Text(
              label,
              textAlign: TextAlign.center,
              softWrap: true,
              style: TextStyle(
                fontSize: 12,
                height: 1.25,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                color: selected
                    ? Theme.of(context).colorScheme.primary
                    : Brand.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _catalogContents(
    String l,
    Query q,
    AsyncValue<List<Product>> products,
  ) => [
    Container(
      key: productAnchor,
      child: _heading(
        tab == 3
            ? tr(l, 'favorites')
            : search.isNotEmpty
            ? '${tr(l, 'searchResults')} “$search”'
            : tab == 1
            ? _categoryTitle(l)
            : tr(l, 'latestProducts'),
        tab == 3 || tab == 1
            ? null
            : TextButton(
                onPressed: () => choose(null),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(fontSize: 11),
                ),
                child: Text(tr(l, 'showAll')),
              ),
        compact: true,
      ),
    ),
    if (tab != 3 && category != null)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _filterMenu(
              icon: Icons.sort_rounded,
              value: sort,
              options: {
                for (final key in ['newest', 'price_asc', 'price_desc'])
                  key: tr(l, key),
              },
              active: sort != 'newest',
              onSelected: (v) => setState(() {
                sort = v;
                page = 0;
              }),
            ),
            _filterMenu(
              icon: Icons.payments_outlined,
              value: priceBand,
              options: {
                for (final key in [
                  'anyPrice',
                  'under25000',
                  'under50000',
                  'over50000',
                ])
                  key: tr(l, key),
              },
              active: priceBand != 'anyPrice',
              onSelected: (v) => setState(() {
                priceBand = v;
                page = 0;
              }),
            ),
            if (search.isNotEmpty ||
                category != null ||
                available ||
                priceBand != 'anyPrice' ||
                sort != 'newest' ||
                condition != 'anyCondition')
              TextButton.icon(
                onPressed: resetBrowse,
                icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                label: Text(tr(l, 'clearFilters')),
              ),
            _filterMenu(
              icon: Icons.sell_outlined,
              value: condition,
              options: {
                for (final key in [
                  'anyCondition',
                  'condition_new',
                  'condition_used',
                  'condition_refurbished',
                ])
                  key == 'anyCondition'
                      ? key
                      : key.replaceFirst('condition_', ''): tr(
                    l,
                    key,
                  ),
              },
              active: condition != 'anyCondition',
              onSelected: (value) => setState(() {
                condition = value;
                page = 0;
              }),
            ),
            FilterChip(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              label: Text(
                tr(l, 'available'),
                style: const TextStyle(fontSize: 12),
              ),
              selected: available,
              onSelected: (v) => setState(() {
                available = v;
                page = 0;
              }),
              backgroundColor: Colors.white,
              side: const BorderSide(color: Brand.border),
            ),
          ],
        ),
      ),
    products.when(
      data: (items) => items.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    tab == 3 ? Icons.favorite_border : Icons.search_off_rounded,
                    size: 48,
                    color: Brand.muted,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tr(l, tab == 3 ? 'emptyFavorites' : 'noMatchingProducts'),
                    textAlign: TextAlign.center,
                  ),
                  if (tab != 3)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        tr(l, 'searchEmptyHint'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Brand.muted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => choose(null),
                    icon: const Icon(Icons.grid_view_outlined),
                    label: Text(tr(l, 'browseProducts')),
                  ),
                  if (tab != 3 && search.isNotEmpty)
                    TextButton.icon(
                      onPressed: () {
                        resetBrowse();
                        searchFocus.requestFocus();
                      },
                      icon: const Icon(Icons.search),
                      label: Text(tr(l, 'clearSearch')),
                    ),
                  if (tab != 3 &&
                      (category != null ||
                          available ||
                          priceBand != 'anyPrice' ||
                          condition != 'anyCondition'))
                    TextButton.icon(
                      onPressed: () => resetBrowse(keepSearch: true),
                      icon: const Icon(Icons.filter_alt_off_outlined),
                      label: Text(tr(l, 'clearFilters')),
                    ),
                  if (tab != 3 && search.isNotEmpty && page == 0)
                    EmptyScreenBanner(
                      placement: 'empty_search',
                      language: l,
                      onOpen: choose,
                      onOffers: () => context.push('/offers'),
                    ),
                ],
              ),
            )
          : LayoutBuilder(
              builder: (c, size) {
                final layout = CatalogLayout(
                  size.maxWidth,
                  MediaQuery.textScalerOf(c),
                );
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: layout.columns,
                    mainAxisExtent: layout.extent,
                    crossAxisSpacing: layout.gap,
                    mainAxisSpacing: layout.gap,
                  ),
                  itemBuilder: (c, i) =>
                      ProductCard(product: items[i], index: i),
                );
              },
            ),
      loading: () => const CatalogPlaceholder(),
      error: (e, s) => LoadFailure(
        language: l,
        retry: () {
          if (tab == 3) {
            ref.invalidate(favoriteCatalogProvider(page));
          } else {
            ref.invalidate(catalogProvider(q));
          }
        },
      ),
    ),
    if (page > 0 || products.value?.length == 20)
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (page > 0)
            IconButton(
              onPressed: () => setState(() => page--),
              icon: const Icon(Icons.chevron_left),
            ),
          Text('${page + 1}'),
          TextButton(
            onPressed: products.value?.length == 20
                ? () => setState(() => page++)
                : null,
            child: Text(tr(l, 'more')),
          ),
        ],
      ),
  ];

  Widget _searchSuggestions(String l, List<Product> products) {
    final term = searchController.text.trim().toLowerCase();
    final categories = (ref.watch(categoriesProvider).value ?? <Json>[])
        .where(
          (row) =>
              term.isNotEmpty &&
              localized(row['name'], l).toLowerCase().contains(term),
        )
        .take(3);
    final matches = products
        .where(
          (p) =>
              term.isNotEmpty &&
              localized(p.name, l).toLowerCase().contains(term),
        )
        .take(3);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Brand.border),
      ),
      child: Material(
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr(
                      l,
                      term.isEmpty ? 'recentSearches' : 'searchSuggestions',
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (term.isEmpty && recentSearches.isNotEmpty)
                  TextButton(
                    onPressed: () => _saveSearches([]),
                    child: Text(
                      tr(l, 'clearSearchHistory'),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                IconButton(
                  tooltip: tr(l, 'closeSearchSuggestions'),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 17),
                  onPressed: searchFocus.unfocus,
                ),
              ],
            ),
            if (term.isEmpty && recentSearches.isEmpty)
              Text(
                tr(l, 'noRecentSearches'),
                style: const TextStyle(fontSize: 12, color: Brand.muted),
              ),
            if (term.isEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final recent in recentSearches)
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.history, size: 14),
                      label: Text(recent, style: const TextStyle(fontSize: 11)),
                      onPressed: () => submitSearch(recent),
                    ),
                ],
              ),
            if (term.isNotEmpty) ...[
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.search, size: 18),
                title: Text(
                  searchController.text.trim(),
                  style: const TextStyle(fontSize: 12),
                ),
                onTap: () => submitSearch(searchController.text),
              ),
              for (final row in categories)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Brand.categoryIcon(row['slug'] as String),
                    size: 18,
                  ),
                  title: Text(
                    localized(row['name'], l),
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () {
                    searchFocus.unfocus();
                    searchController.clear();
                    setState(() => search = '');
                    choose(row['id'] as String);
                  },
                ),
              for (final p in matches)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.shopping_bag_outlined, size: 18),
                  title: Text(
                    localized(p.name, l),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () {
                    _saveSearches(
                      rememberSearch(recentSearches, searchController.text),
                    );
                    searchFocus.unfocus();
                    context.push('/product/${p.id}');
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _search(String l) => TextField(
    controller: searchController,
    focusNode: searchFocus,
    onTap: () {
      restartSearchTimeout();
      if (tab == 2) setState(() => tab = 0);
      if (scroll.hasClients) scroll.jumpTo(0);
    },
    decoration: InputDecoration(
      isDense: true,
      constraints: const BoxConstraints(maxHeight: 44),
      hintText: tr(l, 'search'),
      hintStyle: const TextStyle(fontSize: 13, color: Brand.muted),
      filled: true,
      fillColor: const Color(0xfff4f3f9),
      prefixIcon: const Icon(Icons.search, color: Brand.muted),
      suffixIcon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (searchController.text.isNotEmpty)
            IconButton(
              tooltip: tr(l, 'clearSearch'),
              icon: const Icon(Icons.close),
              onPressed: () {
                debounce?.cancel();
                searchController.clear();
                restartSearchTimeout();
                setState(() {
                  search = '';
                  page = 0;
                });
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && scroll.hasClients) scroll.jumpTo(0);
                });
              },
            ),
          if (MediaQuery.sizeOf(context).width >= 760)
            Container(
              margin: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: IconButton(
                tooltip: tr(l, 'searchAction'),
                onPressed: () => submitSearch(searchController.text),
                icon: const Icon(
                  Icons.arrow_forward,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
        ],
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: Color.lerp(
            const Color(0xffe9e6f0),
            Colors.black,
            tab == 0 ? homeHeaderProgress : 0,
          )!,
          width: 1,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: Color.lerp(
            Theme.of(context).colorScheme.primary,
            Colors.black,
            tab == 0 ? homeHeaderProgress : 0,
          )!,
          width: 1,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
    textInputAction: TextInputAction.search,
    onSubmitted: submitSearch,
    onChanged: (v) {
      restartSearchTimeout();
      setState(() {});
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 300), () {
        if (mounted) {
          setState(() {
            search = v.trim();
            category = null;
            sort = 'newest';
            condition = 'anyCondition';
            available = false;
            priceBand = 'anyPrice';
            page = 0;
            tab = 0;
          });
        }
      });
    },
  );
  Widget _heading(String text, Widget? action, {bool compact = false}) =>
      Padding(
        padding: EdgeInsets.only(bottom: compact ? 4 : 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: compact ? 16 : 23,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -.6,
                ),
              ),
            ),
            ?action,
          ],
        ),
      );
  Widget _filterMenu({
    required IconData icon,
    required String value,
    required Map<String, String> options,
    required bool active,
    required ValueChanged<String> onSelected,
  }) => PopupMenuButton<String>(
    initialValue: value,
    tooltip: options[value] ?? '',
    onSelected: onSelected,
    color: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 6,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    itemBuilder: (_) => [
      for (final entry in options.entries)
        PopupMenuItem(
          value: entry.key,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  entry.value,
                  style: TextStyle(
                    fontSize: 13,
                    color: entry.key == value
                        ? Theme.of(context).colorScheme.primary
                        : Brand.ink,
                    fontWeight: entry.key == value
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ),
              if (entry.key == value)
                Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
            ],
          ),
        ),
    ],
    child: Container(
      constraints: const BoxConstraints(maxWidth: 185, minHeight: 36),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: active
            ? Theme.of(context).colorScheme.primaryContainer
            : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? Theme.of(context).colorScheme.primary : Brand.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              options[value] ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: active
                    ? Theme.of(context).colorScheme.primary
                    : Brand.ink,
              ),
            ),
          ),
          const SizedBox(width: 5),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16,
            color: Brand.muted,
          ),
        ],
      ),
    ),
  );

  Widget _cart(String l) {
    final items = ref.watch(cartProvider);
    if (items.isEmpty) {
      final colors = Theme.of(context).colorScheme;
      return ListView(
        padding: const EdgeInsets.all(26),
        children: [
          _heading(tr(l, 'cart'), null),
          const SizedBox(height: 24),
          Center(
            child: Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.shopping_bag_outlined,
                size: 49,
                color: colors.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            tr(l, 'cartIsEmpty'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 20),
          Center(
            child: FilledButton.icon(
              onPressed: () => changeTab(0),
              icon: const Icon(Icons.storefront_outlined),
              label: Text(tr(l, 'continueShopping')),
            ),
          ),
          EmptyScreenBanner(
            placement: 'empty_cart',
            language: l,
            onOpen: choose,
            onOffers: () => context.push('/offers'),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _heading('${tr(l, 'cart')} 🛒', null),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(40),
            child: Text(tr(l, 'empty'), textAlign: TextAlign.center),
          ),
        for (final e in items.values)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Brand.border),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 58,
                  height: 64,
                  child: ProductVisual(product: e.$1),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        localized(e.$1.name, l),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (e.$1.attributes.isNotEmpty)
                        Text(
                          variantLabel(e.$1.attributes, l),
                          style: const TextStyle(
                            color: Brand.muted,
                            fontSize: 12,
                          ),
                        ),
                      CurrencyText(
                        money(e.$1.price * e.$2, l),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            iconSize: 20,
                            tooltip: tr(l, e.$2 == 1 ? 'remove' : 'decrease'),
                            onPressed: () => _change(e.$1, e.$2 - 1, l),
                            icon: Icon(
                              e.$2 == 1
                                  ? Icons.delete_outline
                                  : Icons.remove_circle_outline,
                            ),
                          ),
                          Text(
                            '${e.$2}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            iconSize: 20,
                            tooltip: tr(l, 'increase'),
                            onPressed: e.$2 < e.$1.stock && e.$2 < 99
                                ? () => _change(e.$1, e.$2 + 1, l)
                                : null,
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        CurrencyText(
          '${tr(l, 'subtotal')}: ${money(items.values.fold(0, (a, e) => a + e.$1.price * e.$2), l)}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(tr(l, 'deliveryInfo'), style: const TextStyle(color: Brand.muted)),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: items.isEmpty ? null : () => context.push('/checkout'),
          child: Text(
            '${tr(l, 'checkout')} →',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Future<void> _change(Product p, int n, String l) async {
    try {
      await ref.read(cartProvider.notifier).change(p, n);
    } catch (_) {
      if (mounted) reportError(context, l);
    }
  }
}

class ProductVisual extends StatelessWidget {
  final Product product;
  final int index;
  const ProductVisual({super.key, required this.product, this.index = 0});
  @override
  Widget build(BuildContext context) {
    if (product.image.isNotEmpty) {
      return ColoredBox(
        color: Colors.white,
        child: SizedBox.expand(
          child: ClipRect(
            child: ProductImage(url: product.image, fit: BoxFit.cover),
          ),
        ),
      );
    }
    return ColoredBox(
      color: Brand.pastels[product.visualIndex ?? index % Brand.pastels.length],
      child: Center(
        child: Text(
          product.emoji ?? '🛍️',
          style: const TextStyle(
            fontSize: 70,
            fontFamilyFallback: ['Segoe UI Emoji', 'Noto Color Emoji'],
          ),
        ),
      ),
    );
  }
}

class ProductCard extends ConsumerWidget {
  final Product product;
  final int index;
  const ProductCard({super.key, required this.product, this.index = 0});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = product, l = ref.watch(localeProvider);
    final layout = CatalogLayout(320, MediaQuery.textScalerOf(context));
    final attributes = variantLabel(p.attributes, l);
    final stockLabel = p.stock <= 0
        ? tr(l, 'unavailable')
        : tr(l, p.stock <= 3 ? 'cardLowStock' : 'cardInStock');
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xffeeeeF2)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1.35,
            child: Stack(
              fit: StackFit.expand,
              children: [
                InkWell(
                  onTap: () => context.push('/product/${p.id}'),
                  child: ProductVisual(product: p, index: index),
                ),
                if (p.original != null && p.original! > p.price)
                  IgnorePointer(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final side = (constraints.maxWidth * .24)
                            .clamp(27.0, 48.0)
                            .toDouble();
                        return Align(
                          alignment: AlignmentDirectional.topStart,
                          child: Padding(
                            padding: EdgeInsets.all(side * .15),
                            child: Container(
                              width: side,
                              height: side * .76,
                              padding: EdgeInsets.symmetric(
                                horizontal: side * .08,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xffc8102e),
                                borderRadius: BorderRadius.circular(side * .15),
                              ),
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '−${((p.original! - p.price) * 100 / p.original!).round()}%',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: side * .34,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                PositionedDirectional(
                  end: 7,
                  top: 7,
                  child: FavoriteButton(
                    productId: p.id,
                    productName: localized(p.name, l),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 3, 8, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () => context.push('/product/${p.id}'),
                  child: SizedBox(
                    height: layout.titleHeight,
                    child: Text(
                      localized(p.name, l),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 1),
                SizedBox(
                  height: layout.priceHeight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        CurrencyText(
                          money(p.price, l),
                          style: const TextStyle(
                            color: Brand.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (p.original != null && p.original! > p.price) ...[
                          const SizedBox(width: 5),
                          CurrencyText(
                            money(p.original!, l),
                            style: const TextStyle(
                              color: Brand.muted,
                              fontSize: 10,
                              decoration: TextDecoration.lineThrough,
                              decorationColor: Brand.muted,
                              decorationThickness: 1.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  height: layout.detailHeight,
                  child: Tooltip(
                    message: attributes,
                    child: Text(
                      attributes,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        height: 1.1,
                        color: Brand.muted,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: layout.detailHeight,
                  child: Row(
                    children: [
                      Icon(
                        p.stock > 0
                            ? Icons.check_circle_outline
                            : Icons.remove_circle_outline,
                        size: 11,
                        color: p.stock <= 0
                            ? Brand.muted
                            : p.stock <= 3
                            ? const Color(0xff9c6010)
                            : const Color(0xff237345),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          stockLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.1,
                            fontWeight: FontWeight.w500,
                            color: p.stock <= 0
                                ? Brand.muted
                                : p.stock <= 3
                                ? const Color(0xff9c6010)
                                : const Color(0xff237345),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(child: ProductRating(product: p.id)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
