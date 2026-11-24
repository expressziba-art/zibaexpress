import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/store.dart';
import 'main.dart' show ZibaApp, detailProvider;

final sampleCategories = <Json>[
  {
    "id": "electronics",
    "slug": "electronics",
    "name": {"en": "Electronics", "ar": "إلكترونيات", "ckb": "ئەلیکترۆنیات"},
  },
  {
    "id": "fashion",
    "slug": "fashion",
    "name": {"en": "Fashion", "ar": "أزياء", "ckb": "مۆدە"},
  },
  {
    "id": "beauty",
    "slug": "beauty",
    "name": {"en": "Beauty", "ar": "جمال", "ckb": "جوانکاری"},
  },
  {
    "id": "home",
    "slug": "home",
    "name": {"en": "Home & Living", "ar": "المنزل", "ckb": "ماڵ و ژیان"},
  },
  {
    "id": "accessories",
    "slug": "accessories",
    "name": {"en": "Accessories", "ar": "إكسسوارات", "ckb": "پێداویستی"},
  },
  {
    "id": "sports",
    "slug": "sports",
    "name": {"en": "Sports", "ar": "رياضة", "ckb": "وەرزش"},
  },
];
final samples = <Json>[
  {
    "id": "1",
    "variant_id": "variant-1",
    "category_id": "electronics",
    "category_name": {
      "en": "Electronics",
      "ar": "إلكترونيات",
      "ckb": "ئەلیکترۆنیات",
    },
    "name": {
      "en": "Wireless Bluetooth Headphones",
      "ar": "سماعات بلوتوث لاسلكية",
      "ckb": "گوێگرەی بێوایەر",
    },
    "price": 39000,
    "original_price": 52000,
    "stock": 12,
    "attributes": {"color": "Classic"},
    "description": {
      "en":
          "Sample product for exploring ZibaExpress. No real orders in this preview.",
      "ar": "منتج تجريبي. لا تتوفر طلبات حقيقية في المعاينة.",
      "ckb": "کاڵای نموونەیی. داواکاری ڕاستەقینە بەردەست نییە.",
    },
    "image_url": "",
    "visual_emoji": "🎧",
    "visual_index": 0,
  },
  {
    "id": "2",
    "variant_id": "variant-2",
    "category_id": "fashion",
    "category_name": {"en": "Fashion", "ar": "أزياء", "ckb": "مۆدە"},
    "name": {
      "en": "Everyday Classic Sneakers",
      "ar": "حذاء رياضي كلاسيكي",
      "ckb": "پێڵاوی وەرزشی کلاسیک",
    },
    "price": 45000,
    "original_price": 60000,
    "stock": 12,
    "attributes": {"color": "Classic"},
    "description": {
      "en":
          "Sample product for exploring ZibaExpress. No real orders in this preview.",
      "ar": "منتج تجريبي. لا تتوفر طلبات حقيقية في المعاينة.",
      "ckb": "کاڵای نموونەیی. داواکاری ڕاستەقینە بەردەست نییە.",
    },
    "image_url": "",
    "visual_emoji": "👟",
    "visual_index": 1,
  },
  {
    "id": "3",
    "variant_id": "variant-3",
    "category_id": "beauty",
    "category_name": {"en": "Beauty", "ar": "جمال", "ckb": "جوانکاری"},
    "name": {
      "en": "Premium Skincare Collection",
      "ar": "مجموعة عناية بالبشرة",
      "ckb": "کۆمەڵەی چاودێری پێست",
    },
    "price": 28000,
    "original_price": 35000,
    "stock": 12,
    "attributes": {"color": "Classic"},
    "description": {
      "en":
          "Sample product for exploring ZibaExpress. No real orders in this preview.",
      "ar": "منتج تجريبي. لا تتوفر طلبات حقيقية في المعاينة.",
      "ckb": "کاڵای نموونەیی. داواکاری ڕاستەقینە بەردەست نییە.",
    },
    "image_url": "",
    "visual_emoji": "🧴",
    "visual_index": 2,
  },
  {
    "id": "4",
    "variant_id": "variant-4",
    "category_id": "accessories",
    "category_name": {
      "en": "Accessories",
      "ar": "إكسسوارات",
      "ckb": "پێداویستی",
    },
    "name": {
      "en": "Minimalist Everyday Handbag",
      "ar": "حقيبة يد يومية",
      "ckb": "جانتای ڕۆژانە",
    },
    "price": 55000,
    "original_price": 72000,
    "stock": 12,
    "attributes": {"color": "Classic"},
    "description": {
      "en":
          "Sample product for exploring ZibaExpress. No real orders in this preview.",
      "ar": "منتج تجريبي. لا تتوفر طلبات حقيقية في المعاينة.",
      "ckb": "کاڵای نموونەیی. داواکاری ڕاستەقینە بەردەست نییە.",
    },
    "image_url": "",
    "visual_emoji": "👜",
    "visual_index": 3,
  },
  {
    "id": "5",
    "variant_id": "variant-5",
    "category_id": "electronics",
    "category_name": {
      "en": "Electronics",
      "ar": "إلكترونيات",
      "ckb": "ئەلیکترۆنیات",
    },
    "name": {
      "en": "Smart Fitness Watch",
      "ar": "ساعة لياقة ذكية",
      "ckb": "کاتژمێری زیرەک",
    },
    "price": 65000,
    "original_price": 85000,
    "stock": 12,
    "attributes": {"color": "Classic"},
    "description": {
      "en":
          "Sample product for exploring ZibaExpress. No real orders in this preview.",
      "ar": "منتج تجريبي. لا تتوفر طلبات حقيقية في المعاينة.",
      "ckb": "کاڵای نموونەیی. داواکاری ڕاستەقینە بەردەست نییە.",
    },
    "image_url": "",
    "visual_emoji": "⌚",
    "visual_index": 4,
  },
  {
    "id": "6",
    "variant_id": "variant-6",
    "category_id": "home",
    "category_name": {
      "en": "Home & Living",
      "ar": "المنزل",
      "ckb": "ماڵ و ژیان",
    },
    "name": {
      "en": "Modern Table Lamp",
      "ar": "مصباح طاولة عصري",
      "ckb": "چرای سەر مێز",
    },
    "price": 32000,
    "original_price": 40000,
    "stock": 12,
    "attributes": {"color": "Classic"},
    "description": {
      "en":
          "Sample product for exploring ZibaExpress. No real orders in this preview.",
      "ar": "منتج تجريبي. لا تتوفر طلبات حقيقية في المعاينة.",
      "ckb": "کاڵای نموونەیی. داواکاری ڕاستەقینە بەردەست نییە.",
    },
    "image_url": "",
    "visual_emoji": "💡",
    "visual_index": 5,
  },
  {
    "id": "7",
    "variant_id": "variant-7",
    "category_id": "sports",
    "category_name": {"en": "Sports", "ar": "رياضة", "ckb": "وەرزش"},
    "name": {
      "en": "Sport Training Essentials",
      "ar": "مستلزمات التدريب الرياضي",
      "ckb": "پێداویستی وەرزش",
    },
    "price": 24000,
    "original_price": 30000,
    "stock": 12,
    "attributes": {"color": "Classic"},
    "description": {
      "en":
          "Sample product for exploring ZibaExpress. No real orders in this preview.",
      "ar": "منتج تجريبي. لا تتوفر طلبات حقيقية في المعاينة.",
      "ckb": "کاڵای نموونەیی. داواکاری ڕاستەقینە بەردەست نییە.",
    },
    "image_url": "",
    "visual_emoji": "🏀",
    "visual_index": 6,
  },
  {
    "id": "8",
    "variant_id": "variant-8",
    "category_id": "fashion",
    "category_name": {"en": "Fashion", "ar": "أزياء", "ckb": "مۆدە"},
    "name": {
      "en": "Casual Cotton Hoodie",
      "ar": "سترة قطنية يومية",
      "ckb": "بلوزی پەمۆیی",
    },
    "price": 37000,
    "original_price": 49000,
    "stock": 12,
    "attributes": {"color": "Classic"},
    "description": {
      "en":
          "Sample product for exploring ZibaExpress. No real orders in this preview.",
      "ar": "منتج تجريبي. لا تتوفر طلبات حقيقية في المعاينة.",
      "ckb": "کاڵای نموونەیی. داواکاری ڕاستەقینە بەردەست نییە.",
    },
    "image_url": "",
    "visual_emoji": "🧥",
    "visual_index": 7,
  },
];
Json sampleDetail(String id) {
  final row = samples.firstWhere((r) => r['id'] == id);
  return {
    ...row,
    'product_images': <Json>[],
    'product_variants': <Json>[
      {
        'id': row['variant_id'],
        'price': row['price'],
        'original_price': row['original_price'],
        'stock': row['stock'],
        'attributes': {
          'edition': {'en': 'Classic', 'ar': 'كلاسيكي', 'ckb': 'کلاسیک'},
        },
      },
      {
        'id': 'variant-$id-plus',
        'price': (row['price'] as int) + 5000,
        'original_price': null,
        'stock': 2,
        'attributes': {
          'edition': {'en': 'Plus', 'ar': 'بلس', 'ckb': 'پڵەس'},
        },
      },
      {
        'id': 'variant-$id-limited',
        'price': (row['price'] as int) + 10000,
        'original_price': null,
        'stock': 0,
        'attributes': {
          'edition': {'en': 'Limited', 'ar': 'محدود', 'ckb': 'سنووردار'},
        },
      },
    ],
  };
}

List<Product> browse(Query q) {
  final rows = samples
      .where(
        (r) =>
            (q.category == null || r['category_id'] == q.category) &&
            (q.minPrice == null || (r['price'] as num) >= q.minPrice!) &&
            (q.maxPrice == null || (r['price'] as num) <= q.maxPrice!) &&
            (!q.available || (r['stock'] as num) > 0) &&
            (q.condition == 'anyCondition' || r['condition'] == q.condition) &&
            q.search
                .trim()
                .toLowerCase()
                .split(RegExp(r'\s+'))
                .every(
                  (term) =>
                      '${r['name']} ${r['brand'] ?? ''} ${r['keywords'] ?? ''}'
                          .toLowerCase()
                          .contains(term),
                ),
      )
      .toList();
  if (q.sort == 'price_asc') {
    rows.sort((a, b) => (a['price'] as int).compareTo(b['price'] as int));
  }
  if (q.sort == 'price_desc') {
    rows.sort((a, b) => (b['price'] as int).compareTo(a['price'] as int));
  }
  return rows.skip(q.page * 20).take(20).map(Product.fromJson).toList();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Isolated preview endpoint. Providers below supply all catalog data locally.
  await Supabase.initialize(
    url: 'http://127.0.0.1:54321',
    publishableKey: 'demo-preview-no-backend',
  );
  runApp(
    ProviderScope(
      overrides: [
        demoModeProvider.overrideWithValue(true),
        catalogProvider.overrideWith((ref, q) async => browse(q)),
        categoriesProvider.overrideWith((ref) async => sampleCategories),
        bannersProvider.overrideWith((ref) async => <Json>[]),
        emptyCartBannersProvider.overrideWith((ref) async => <Json>[]),
        favoriteCatalogProvider.overrideWith((ref, page) async {
          final ids = ref.watch(favoritesProvider);
          return samples
              .where((r) => ids.contains(r['id']))
              .skip(page * 20)
              .take(20)
              .map(Product.fromJson)
              .toList();
        }),
        detailProvider.overrideWith((ref, id) async => sampleDetail(id)),
      ],
      child: const Banner(
        message: 'SAMPLE DATA',
        location: BannerLocation.topEnd,
        textDirection: TextDirection.ltr,
        layoutDirection: TextDirection.ltr,
        child: ZibaApp(),
      ),
    ),
  );
}
