import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef Json = Map<String, dynamic>;
final demoModeProvider = Provider<bool>((ref) => false);
final db = Supabase.instance.client;
final preferences = SharedPreferencesAsync();
final sessionProvider = StreamProvider<AuthState>(
  (ref) => db.auth.onAuthStateChange,
);
final localeProvider = NotifierProvider<LocaleState, String>(LocaleState.new);

class LocaleState extends Notifier<String> {
  @override
  String build() {
    ref.listen(sessionProvider, (previous, next) {
      if (previous?.value?.session?.user.id != next.value?.session?.user.id &&
          next.value?.session != null) {
        _loadRemote();
      }
    });
    _load();
    return 'en';
  }

  Future<void> _load() async {
    final value = await preferences.getString('locale');
    if (value != null && ['en', 'ar', 'ckb'].contains(value)) state = value;
  }

  Future<void> set(String value) async {
    state = value;
    await preferences.setString('locale', value);
    final user = db.auth.currentUser;
    if (user != null) {
      try {
        await db.from('profiles').update({'locale': value}).eq('id', user.id);
      } catch (_) {
        /* Retain the local language preference while offline. */
      }
    }
  }

  Future<void> _loadRemote() async {
    final user = db.auth.currentUser;
    if (user == null) return;
    try {
      final row = await db
          .from('profiles')
          .select('locale')
          .eq('id', user.id)
          .single();
      final value = row['locale'] as String;
      if (['en', 'ar', 'ckb'].contains(value) &&
          db.auth.currentUser?.id == user.id) {
        state = value;
        await preferences.setString('locale', value);
      }
    } catch (_) {
      /* Local preference remains usable without network access. */
    }
  }
}

String localized(dynamic value, String locale) {
  final map = value as Map<String, dynamic>?;
  return (map?[locale] ?? map?['en'] ?? '').toString();
}

String variantLabel(Json attributes, String locale) => attributes.values
    .map((value) => value is Map ? localized(value, locale) : value.toString())
    .join(' · ');

class Product {
  final String? emoji;
  final int? visualIndex;
  final Json? categoryName;
  final String id, variantId, image;
  final Json name, description, attributes;
  final int price, stock;
  final int? original;
  Product.fromJson(Json j)
    : emoji = j['visual_emoji'] as String?,
      visualIndex = j['visual_index'] as int?,
      categoryName = j['category_name'] as Json?,
      id = j['id'] as String,
      variantId = j['variant_id'] as String,
      image = (j['image_url'] ?? '') as String,
      name = j['name'] as Json,
      description = (j['description'] ?? <String, dynamic>{}) as Json,
      attributes = (j['attributes'] ?? <String, dynamic>{}) as Json,
      price = (j['price'] as num).toInt(),
      stock = (j['stock'] as num).toInt(),
      original = (j['original_price'] as num?)?.toInt();
  Json toJson() => {
    'visual_emoji': emoji,
    'visual_index': visualIndex,
    'category_name': categoryName,
    'id': id,
    'variant_id': variantId,
    'image_url': image,
    'name': name,
    'description': description,
    'attributes': attributes,
    'price': price,
    'stock': stock,
    'original_price': original,
  };
}

class Query {
  final String search, sort, condition;
  final String? category;
  final int page;
  final int? minPrice, maxPrice;
  final bool available;
  const Query({
    this.condition = 'anyCondition',
    this.search = '',
    this.sort = 'newest',
    this.category,
    this.page = 0,
    this.available = false,
    this.minPrice,
    this.maxPrice,
  });
  @override
  bool operator ==(Object other) =>
      other is Query &&
      condition == other.condition &&
      search == other.search &&
      sort == other.sort &&
      category == other.category &&
      page == other.page &&
      available == other.available &&
      minPrice == other.minPrice &&
      maxPrice == other.maxPrice;
  @override
  int get hashCode => Object.hash(
    search,
    sort,
    category,
    page,
    available,
    minPrice,
    maxPrice,
    condition,
  );
}

final catalogProvider = FutureProvider.autoDispose.family<List<Product>, Query>(
  (ref, q) async {
    final result = await db
        .rpc<List<dynamic>>(
          'catalog_v2',
          params: {
            'p_query': q.search.trim(),
            'p_condition': q.condition,
            'p_sort': q.sort,
            'p_category': q.category,
            'p_page': q.page,
            'p_available': q.available,
            'p_min': q.minPrice ?? 0,
            'p_max': q.maxPrice ?? 1000000000,
          },
        )
        .timeout(const Duration(seconds: 15));
    // Keep successful pages briefly across tab/route changes. Failed requests
    // are never cached, and explicit refresh still invalidates immediately.
    final retention = ref.keepAlive();
    Timer? expiry;
    ref.onCancel(() {
      expiry?.cancel();
      expiry = Timer(const Duration(minutes: 5), retention.close);
    });
    ref.onResume(() => expiry?.cancel());
    ref.onDispose(() => expiry?.cancel());
    return result.map((e) => Product.fromJson(e as Json)).toList();
  },
);
final favoriteCatalogProvider = FutureProvider.autoDispose
    .family<List<Product>, int>((ref, page) async {
      final ids = ref.watch(favoritesProvider);
      if (ids.isEmpty) return [];
      final rows = await db
          .from('products')
          .select('*,product_variants(*)')
          .inFilter('id', ids.toList())
          .order('created_at', ascending: false)
          .range(page * 20, page * 20 + 19);
      final result = <Product>[];
      for (final row in rows) {
        final variants = (row['product_variants'] as List<dynamic>).cast<Json>()
          ..sort((a, b) => (a['price'] as num).compareTo(b['price'] as num));
        if (variants.isEmpty) continue;
        final v = variants.first;
        result.add(
          Product.fromJson({
            ...row,
            ...v,
            'id': row['id'],
            'variant_id': v['id'],
          }),
        );
      }
      return result;
    });
final categoriesProvider = FutureProvider<List<Json>>(
  (ref) async => await db
      .from('categories')
      .select()
      .eq('active', true)
      .order('position')
      .order('slug'),
);
Future<List<Json>> _loadBanners(String placement) async => await db
    .from('banners')
    .select()
    .eq('placement', placement)
    .isFilter('deleted_at', null)
    .eq('active', true)
    .lte('starts_at', DateTime.now().toUtc().toIso8601String())
    .gte('ends_at', DateTime.now().toUtc().toIso8601String())
    .order('starts_at', ascending: false)
    .limit(5);

final bannersProvider = FutureProvider<List<Json>>(
  (ref) => _loadBanners('home'),
);
final emptyCartBannersProvider = FutureProvider.autoDispose<List<Json>>(
  (ref) => _loadBanners('empty_cart'),
);
final emptyScreenBannersProvider = FutureProvider.autoDispose
    .family<List<Json>, String>(
      (ref, placement) => placement == 'empty_cart'
          ? ref.watch(emptyCartBannersProvider.future)
          : _loadBanners(placement),
    );
final zonesProvider = FutureProvider<List<Json>>(
  (ref) async =>
      await db.from('delivery_zones').select().eq('active', true).order('city'),
);
final ordersProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  ref.watch(sessionProvider);
  if (db.auth.currentUser == null) return [];
  return await db
      .from('orders')
      .select(
        '*,order_status_history(*),order_items(*),return_requests(*),order_packages(*)',
      )
      .eq('user_id', db.auth.currentUser!.id)
      .order('created_at', ascending: false)
      .limit(50);
});
typedef OrderHistoryQuery = ({String bucket, String search, int page});
final orderHistoryProvider = FutureProvider.autoDispose
    .family<Json, OrderHistoryQuery>((ref, q) async {
      ref.watch(sessionProvider);
      if (db.auth.currentUser == null) {
        return {
          'orders': <Json>[],
          'counts': {'active': 0, 'past': 0, 'archived': 0},
          'total_count': 0,
          'has_more': false,
        };
      }
      final userId = db.auth.currentUser!.id;
      final now = DateTime.now().toUtc();
      final found = <Json>[];
      final target = (q.page + 1) * 20;
      final query = q.search.trim().toLowerCase();
      final number = query.replaceFirst(RegExp(r'^#?ze-'), '');
      DateTime? nextExpiry;
      Timer? expiryTimer;
      var disposed = false;
      ref.onDispose(() {
        disposed = true;
        expiryTimer?.cancel();
      });
      for (var offset = 0; found.length <= target; offset += 64) {
        final rows = await db
            .from('orders')
            .select(
              'id,number,status,total,created_at,order_items(name,quantity),return_requests(id,status,reason,customer_note),order_status_history(status,created_at)',
            )
            .eq('user_id', userId)
            .order('created_at', ascending: false)
            .order('id')
            .range(offset, offset + 63)
            .timeout(const Duration(seconds: 15));
        for (final row in rows) {
          final status = row['status'];
          final returns = (row['return_requests'] as List).cast<Json>();
          final openReturn = returns.any(
            (r) => const {
              'requested',
              'approved',
              'collection_scheduled',
              'received',
            }.contains(r['status']),
          );
          var archived = const {
            'cancelled',
            'returned',
            'refunded',
          }.contains(status);
          if (status == 'delivered' && !openReturn) {
            final deliveries =
                (row['order_status_history'] as List)
                    .cast<Json>()
                    .where((h) => h['status'] == 'delivered')
                    .map(
                      (h) => DateTime.parse(h['created_at'] as String).toUtc(),
                    )
                    .toList()
                  ..sort();
            if (deliveries.isNotEmpty) {
              final expires = deliveries.first.add(const Duration(hours: 24));
              archived = !now.isBefore(expires);
              if (!archived &&
                  (nextExpiry == null || expires.isBefore(nextExpiry))) {
                nextExpiry = expires;
              }
            }
          }
          if (archived != (q.bucket == 'archived')) continue;
          if (query.isNotEmpty &&
              !row['number'].toString().contains(number) &&
              !(row['order_items'] as List).cast<Json>().any(
                (i) => (i['name'] as Map).values.any(
                  (name) => name.toString().toLowerCase().contains(query),
                ),
              )) {
            continue;
          }
          found.add(row);
        }
        if (disposed || rows.length < 64) break;
      }
      if (!disposed && nextExpiry != null) {
        expiryTimer = Timer(
          nextExpiry.difference(DateTime.now().toUtc()),
          ref.invalidateSelf,
        );
      }
      return {
        'orders': found.skip(q.page * 20).take(20).toList(),
        'has_more': found.length > target,
      };
    });
final cartProvider = NotifierProvider<CartState, Map<String, (Product, int)>>(
  CartState.new,
);

class CartState extends Notifier<Map<String, (Product, int)>> {
  @override
  Map<String, (Product, int)> build() {
    ref.listen(sessionProvider, (previous, next) {
      if (previous?.value?.session?.user.id != next.value?.session?.user.id) {
        _load();
      }
    });
    Future.microtask(_load);
    return {};
  }

  Future<void> _load() async {
    final user = db.auth.currentUser;
    state = {};
    final raw = await preferences.getString('cart:${user?.id ?? 'guest'}');
    if (raw != null) {
      try {
        final items = jsonDecode(raw) as List<dynamic>;
        state = {
          for (final item in items)
            (item as Json)['variant_id'] as String: (
              Product.fromJson(item),
              (item['quantity'] as num).toInt(),
            ),
        };
      } catch (_) {
        await preferences.remove('cart');
      }
    }
    if (user != null) {
      try {
        final rows = await db
            .from('cart_items')
            .select('quantity,product_variants(*,products(*))')
            .eq('user_id', user.id);
        final remote = <String, (Product, int)>{};
        for (final row in rows) {
          final v = row['product_variants'] as Json?;
          if (v == null) continue;
          final p = v['products'] as Json?;
          if (p == null) continue;
          final item = Product.fromJson({
            ...p,
            ...v,
            'id': p['id'],
            'variant_id': v['id'],
          });
          remote[item.variantId] = (item, (row['quantity'] as num).toInt());
        }
        final guest = await preferences.getString('cart:guest');
        if (guest != null) {
          for (final raw in jsonDecode(guest) as List<dynamic>) {
            final row = raw as Json;
            final p = Product.fromJson(row);
            remote.putIfAbsent(
              p.variantId,
              () => (p, (row['quantity'] as num).toInt()),
            );
          }
          if (remote.isNotEmpty) {
            await db
                .from('cart_items')
                .upsert(
                  remote.values
                      .map(
                        (e) => {
                          'user_id': user.id,
                          'variant_id': e.$1.variantId,
                          'quantity': e.$2,
                        },
                      )
                      .toList(),
                );
          }
          await preferences.remove('cart:guest');
        }
        if (db.auth.currentUser?.id == user.id) state = remote;
      } catch (_) {
        /* Local cache remains usable during a transient outage. */
      }
    }
  }

  Future<void> change(Product p, int quantity) async {
    if (quantity > 0 && (quantity > p.stock || quantity > 99)) {
      throw StateError('Quantity exceeds current stock');
    }
    state = {...state};
    if (quantity <= 0) {
      state.remove(p.variantId);
    } else {
      state[p.variantId] = (p, quantity.clamp(1, 99));
    }
    state = {...state};
    await preferences.setString(
      'cart:${db.auth.currentUser?.id ?? 'guest'}',
      jsonEncode(
        state.values.map((e) => {...e.$1.toJson(), 'quantity': e.$2}).toList(),
      ),
    );
    final user = db.auth.currentUser;
    if (user != null) {
      if (quantity <= 0) {
        await db
            .from('cart_items')
            .delete()
            .eq('user_id', user.id)
            .eq('variant_id', p.variantId);
      } else {
        await db.from('cart_items').upsert({
          'user_id': user.id,
          'variant_id': p.variantId,
          'quantity': quantity.clamp(1, 99),
        });
      }
    }
  }

  Future<void> clear() async {
    state = {};
    await preferences.remove('cart:${db.auth.currentUser?.id ?? 'guest'}');
  }
}

final favoritesProvider = NotifierProvider<FavoriteState, Set<String>>(
  FavoriteState.new,
);

class FavoriteState extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.listen(sessionProvider, (previous, next) {
      if (previous?.value?.session?.user.id != next.value?.session?.user.id) {
        _load();
      }
    });
    Future.microtask(_load);
    return {};
  }

  Future<void> _load() async {
    final user = db.auth.currentUser;
    state = {};
    state =
        (await preferences.getStringList('favorites:${user?.id ?? 'guest'}') ??
                [])
            .toSet();
    if (user != null) {
      try {
        final rows = await db
            .from('wishlists')
            .select('product_id')
            .eq('user_id', user.id);
        if (db.auth.currentUser?.id == user.id) {
          state = rows.map((e) => e['product_id'] as String).toSet();
        }
      } catch (_) {
        /* Use local cache while offline. */
      }
    }
  }

  final _pending = <(String?, String)>{};

  Future<bool?> toggle(String id) async {
    final user = db.auth.currentUser;
    final key = (user?.id, id);
    if (!_pending.add(key)) return null;
    try {
      final adding = !state.contains(id);
      if (user != null) {
        if (adding) {
          await db.from('wishlists').upsert({
            'user_id': user.id,
            'product_id': id,
          });
        } else {
          await db
              .from('wishlists')
              .delete()
              .eq('user_id', user.id)
              .eq('product_id', id);
        }
      }
      if (db.auth.currentUser?.id != user?.id) return null;
      final updated = {...state};
      if (adding) {
        updated.add(id);
      } else {
        updated.remove(id);
      }
      state = updated;
      try {
        await preferences.setStringList(
          'favorites:${user?.id ?? 'guest'}',
          updated.toList(),
        );
      } catch (_) {
        if (user == null) {
          if (db.auth.currentUser == null) {
            final restored = {...state};
            if (adding) {
              restored.remove(id);
            } else {
              restored.add(id);
            }
            state = restored;
          }
          rethrow;
        }
        // Signed-in favourites have already been saved on the server.
      }
      return adding;
    } finally {
      _pending.remove(key);
    }
  }
}
