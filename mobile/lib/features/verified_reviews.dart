import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/store.dart';
import '../core/strings.dart';

final productReviewsProvider = FutureProvider.autoDispose
    .family<Json, (String, int)>((ref, key) async {
      final refresh = Timer(const Duration(minutes: 1), ref.invalidateSelf);
      ref.onDispose(refresh.cancel);
      if (ref.watch(demoModeProvider)) return {'count': 0, 'items': <Json>[]};
      return await db.rpc<Json>(
        'read_item_reviews',
        params: {'p_product': key.$1, 'p_offset': key.$2},
      );
    });

/// Shares the first review page with product details; never invents ratings.
class ProductRating extends ConsumerWidget {
  const ProductRating({super.key, required this.product});
  final String product;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(productReviewsProvider((product, 0))).asData?.value;
    final count = (data?['count'] as num?)?.toInt() ?? 0;
    if (count == 0) return const SizedBox.shrink();
    final average = (data?['average'] as num?)?.toDouble() ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 12, color: Color(0xffb87500)),
        const SizedBox(width: 2),
        Flexible(
          child: Text(
            '${average.toStringAsFixed(1)} ($count)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              color: Color(0xff4b5563),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class ProductReviews extends ConsumerStatefulWidget {
  final String product, language;
  const ProductReviews({
    super.key,
    required this.product,
    required this.language,
  });
  @override
  ConsumerState<ProductReviews> createState() => _ProductReviewsState();
}

class _ProductReviewsState extends ConsumerState<ProductReviews> {
  int offset = 0;
  @override
  Widget build(BuildContext context) {
    final key = (widget.product, offset);
    final l = widget.language;
    return ref
        .watch(productReviewsProvider(key))
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(productReviewsProvider(key)),
            child: Text('${tr(l, "verifiedReviews")} · ${tr(l, "retry")}'),
          ),
          data: (data) {
            final count = data['count'] as int;
            if (count == 0) {
              return ListTile(
                leading: const Icon(Icons.star_outline),
                title: Text(tr(l, 'reviewEmpty')),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr(l, 'verifiedReviews')),
                  subtitle: Text('${data["average"]} / 5 · $count'),
                ),
                for (final row in (data['items'] as List).cast<Json>())
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          label: '${row["rating"]} / 5',
                          child: ExcludeSemantics(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var i = 1; i <= 5; i++)
                                  Icon(
                                    i <= (row['rating'] as num)
                                        ? Icons.star_rounded
                                        : Icons.star_outline_rounded,
                                    size: 20,
                                    color: const Color(0xffd89b16),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          row['body'] as String,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(height: 1.4),
                        ),
                      ],
                    ),
                  ),
                Wrap(
                  children: [
                    if (offset > 0)
                      BackButton(onPressed: () => setState(() => offset -= 10)),
                    if (offset + 10 < count)
                      TextButton(
                        onPressed: () => setState(() => offset += 10),
                        child: Text(tr(l, 'reviewMore')),
                      ),
                  ],
                ),
              ],
            );
          },
        );
  }
}

class ReviewItemButton extends StatefulWidget {
  final String item, language;
  const ReviewItemButton({
    super.key,
    required this.item,
    required this.language,
  });
  @override
  State<ReviewItemButton> createState() => _ReviewItemButtonState();
}

class _ReviewItemButtonState extends State<ReviewItemButton> {
  String? result;
  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.rate_review_outlined),
    label: Text(tr(widget.language, result ?? 'reviewItem')),
    onPressed: result != null
        ? null
        : () async {
            final answer = await showDialog<String>(
              context: context,
              barrierDismissible: false,
              builder: (_) =>
                  _ReviewForm(item: widget.item, l: widget.language),
            );
            if (mounted && answer != null) setState(() => result = answer);
          },
  );
}

class _ReviewForm extends ConsumerStatefulWidget {
  final String item, l;
  const _ReviewForm({required this.item, required this.l});
  @override
  ConsumerState<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends ConsumerState<_ReviewForm> {
  int stars = 0;
  String body = '';
  bool busy = false, failed = false;
  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await db.rpc<String>(
        'submit_item_review',
        params: {
          'p_item': widget.item,
          'p_rating': stars,
          'p_body': body.trim(),
        },
      );
      ref.invalidate(productReviewsProvider);
      if (mounted) {
        Navigator.pop(
          context,
          result == 'existing' ? 'reviewExists' : 'reviewPending',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        title: Text(tr(l, 'reviewItem')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                children: [
                  for (var i = 1; i <= 5; i++)
                    IconButton(
                      tooltip: '$i / 5',
                      isSelected: i <= stars,
                      onPressed: busy ? null : () => setState(() => stars = i),
                      icon: Icon(i <= stars ? Icons.star : Icons.star_border),
                    ),
                ],
              ),
              TextField(
                enabled: !busy,
                maxLength: 3000,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(labelText: tr(l, 'reviewText')),
                onChanged: (v) => setState(() => body = v),
              ),
              if (failed) Text(tr(l, 'reviewFailed')),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: busy || stars == 0 || body.trim().isEmpty
                ? null
                : submit,
            child: busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(),
                  )
                : Text(tr(l, 'reviewSend')),
          ),
        ],
      ),
    );
  }
}
