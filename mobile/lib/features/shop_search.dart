import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/store.dart';
import '../core/strings.dart';
import '../core/feedback_widgets.dart';

final shopSearchProvider = FutureProvider.autoDispose
    .family<List<Json>, String>((ref, term) async {
      final query = term.trim();
      if (query.isEmpty || ref.watch(demoModeProvider)) return [];
      final literal = query
          .replaceAll(r'\', r'\\')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_');
      final rows = await db
          .from('public_shops')
          .select('id,store_name')
          .ilike('store_name', '%$literal%')
          .order('store_name')
          .limit(20);
      return List<Json>.from(rows);
    });

class ShopSearchResults extends ConsumerWidget {
  const ShopSearchResults({
    super.key,
    required this.term,
    required this.language,
  });
  final String term, language;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (term.trim().isEmpty) return const SizedBox.shrink();
    final provider = shopSearchProvider(term.trim());
    return ref
        .watch(provider)
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => LoadFailure(
            language: language,
            retry: () => ref.invalidate(provider),
          ),
          data: (shops) => shops.isEmpty
              ? const SizedBox.shrink()
              : Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Text(
                          language == 'ar'
                              ? 'المتاجر'
                              : language == 'ckb'
                              ? 'فرۆشگاکان'
                              : 'Stores',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      for (final shop in shops)
                        ListTile(
                          leading: const Icon(Icons.storefront_outlined),
                          title: Text(
                            shop['store_name'] as String,
                            style: const TextStyle(
                              color: Color(0xff15803d),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(tr(language, 'visitShop')),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            FocusScope.of(context).unfocus();
                            context.push('/shop/${shop['id']}');
                          },
                        ),
                    ],
                  ),
                ),
        );
  }
}
