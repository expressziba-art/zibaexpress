import '../core/currency_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/store.dart';
import '../core/strings.dart';
import '../main.dart' show money;

final _savedZone = FutureProvider.autoDispose.family<String?, String>((
  ref,
  user,
) async {
  final address = await db
      .from('addresses')
      .select('zone_id')
      .eq('user_id', user)
      .order('is_default', ascending: false)
      .order('id')
      .limit(1)
      .maybeSingle();
  return address?['zone_id'] as String?;
});

class ProductDeliveryQuote extends ConsumerStatefulWidget {
  const ProductDeliveryQuote({super.key});
  @override
  ConsumerState<ProductDeliveryQuote> createState() =>
      _ProductDeliveryQuoteState();
}

class _ProductDeliveryQuoteState extends ConsumerState<ProductDeliveryQuote> {
  String? chosen, chosenFor;

  @override
  Widget build(BuildContext context) {
    final l = ref.watch(localeProvider);
    final demo = ref.watch(demoModeProvider);
    final user = demo
        ? null
        : ref.watch(sessionProvider).value?.session?.user.id;
    final saved = user == null ? null : ref.watch(_savedZone(user)).value;
    final zones = demo
        ? AsyncData<List<Json>>([
            for (final city in ['erbil', 'sulaymaniyah', 'duhok'])
              {
                'id': city,
                'city': tr(l, city),
                'fee': city == 'duhok' ? 6000 : 5000,
              },
          ])
        : ref.watch(zonesProvider);
    return zones.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => TextButton(
        onPressed: () => ref.invalidate(zonesProvider),
        child: Text('${tr(l, "quoteUnavailable")} · ${tr(l, "retry")}'),
      ),
      data: (rows) {
        if (rows.isEmpty) return Text(tr(l, 'quoteUnavailable'));
        final id = chosenFor == user ? chosen ?? saved : saved;
        final zone = rows.where((row) => row['id'] == id).firstOrNull;
        String area(Json row) => [
          row['city'],
          if (row['governorate'] != row['city']) row['governorate'],
        ].whereType<String>().join(', ');
        return PopupMenuButton<String>(
          tooltip: tr(l, 'quoteCity'),
          onSelected: (id) => setState(() {
            chosen = id;
            chosenFor = user;
          }),
          itemBuilder: (_) => [
            for (final row in rows)
              PopupMenuItem(value: row['id'] as String, child: Text(area(row))),
          ],
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                const Icon(Icons.local_shipping_outlined, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CurrencyText(
                        zone == null
                            ? tr(l, 'quoteCity')
                            : '${tr(l, "delivery")} ${area(zone)} · ${money(zone["fee"] as int, l)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (zone != null)
                        Text(
                          _arrival(context, zone, l),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.expand_more, size: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  String _arrival(BuildContext context, Json zone, String l) {
    final min = zone['eta_min_days'], max = zone['eta_max_days'];
    if (min is! int || max is! int || min < 0 || max < min || max > 365) {
      return tr(l, 'quoteNoDate');
    }
    final iraq = DateTime.now().toUtc().add(const Duration(hours: 3));
    final today = DateTime.utc(iraq.year, iraq.month, iraq.day);
    String date(int days) => MaterialLocalizations.of(
      context,
    ).formatShortDate(today.add(Duration(days: days)));
    final range = min == max ? date(min) : '${date(min)} – ${date(max)}';
    return '${tr(l, "quoteArrival")}: $range';
  }
}
