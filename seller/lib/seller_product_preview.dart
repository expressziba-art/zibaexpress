import 'package:flutter/material.dart';

import 'seller_auth.dart';
import 'seller_language.dart';
import 'seller_product_editor.dart';

int sellerGridColumns(double width) => (width / 240).floor().clamp(2, 6);
String sellerLabel(BuildContext context, String en, String ar, String ku) =>
    switch (SellerLanguage.of(context).code) {
      'ar' => ar,
      'ckb' => ku,
      _ => en,
    };

class SellerPhoto extends StatelessWidget {
  const SellerPhoto({super.key, required this.path, this.fit = BoxFit.cover});
  final String? path;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) {
    final background = Theme.of(context).colorScheme.surfaceContainerHighest;
    if (path == null || path!.isEmpty) {
      return ColoredBox(
        color: background,
        child: const Center(child: Icon(Icons.image_outlined)),
      );
    }
    return Image.network(
      db.storage.from('seller-product-photos').getPublicUrl(path!),
      fit: fit,
      frameBuilder: (context, child, frame, synchronous) => AnimatedOpacity(
        opacity: frame == null ? 0 : 1,
        duration: MediaQuery.disableAnimationsOf(context) || synchronous
            ? Duration.zero
            : const Duration(milliseconds: 220),
        child: child,
      ),
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : ColoredBox(
              color: background,
              child: const Center(child: Icon(Icons.image_outlined)),
            ),
      errorBuilder: (_, _, _) => ColoredBox(
        color: background,
        child: const Center(child: Icon(Icons.broken_image_outlined)),
      ),
    );
  }
}

class SellerProductGrid extends StatelessWidget {
  const SellerProductGrid({super.key, this.rows, this.onChanged});
  final List<Json>? rows;
  final VoidCallback? onChanged;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = sellerGridColumns(box.maxWidth);
      final width = (box.maxWidth - (columns - 1) * 8) / columns;
      final height = width + MediaQuery.textScalerOf(context).scale(82) + 32;
      return GridView.builder(
        key: const PageStorageKey('seller-product-grid'),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          mainAxisExtent: height,
        ),
        itemCount: rows?.length ?? 6,
        itemBuilder: (context, index) {
          final row = rows?[index];
          if (row == null) {
            return ExcludeSemantics(
              child: Card(
                child: Column(
                  children: [
                    Expanded(
                      child: Container(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: LinearProgressIndicator(),
                    ),
                  ],
                ),
              ),
            );
          }
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SellerProductPreview(product: row),
                  ),
                );
                onChanged?.call();
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: SellerPhoto(path: row['photo_path'])),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${row['name']}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          'IQD ${row['price']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          sellerProductStatus(context, '${row['status']}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

String sellerProductStatus(BuildContext c, String status) => switch (status) {
  'approved' => sellerLabel(c, 'Approved', 'معتمد', 'پەسەندکراو'),
  'pending' => sellerLabel(c, 'In review', 'قيد المراجعة', 'لە پێداچوونەوە'),
  'draft' => sellerLabel(c, 'Draft', 'مسودة', 'ڕەشنووس'),
  'rejected' => sellerLabel(
    c,
    'Needs changes',
    'يحتاج تعديلات',
    'پێویستی بە گۆڕانکارییە',
  ),
  _ => status,
};

class SellerProductPreview extends StatefulWidget {
  const SellerProductPreview({super.key, required this.product});
  final Json product;
  @override
  State<SellerProductPreview> createState() => _SellerProductPreviewState();
}

class _SellerProductPreviewState extends State<SellerProductPreview> {
  int photo = 0;
  late final paths = <String>{
    for (final item in (widget.product['media'] as List? ?? []))
      if (item['kind'] == 'image' && item['path'] is String)
        item['path'] as String,
    if (widget.product['photo_path'] is String)
      widget.product['photo_path'] as String,
  }.toList();
  @override
  Widget build(BuildContext context) {
    final row = widget.product;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          sellerLabel(
            context,
            'Product preview',
            'معاينة المنتج',
            'پێشبینینی کاڵا',
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            icon: const Icon(Icons.edit_outlined),
            label: Text(
              sellerLabel(
                context,
                'Edit product',
                'تعديل المنتج',
                'دەستکاری کاڵا',
              ),
            ),
            onPressed: row['status'] == 'deleted'
                ? null
                : () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SellerProductEditor(product: row),
                      ),
                    );
                    if (context.mounted) Navigator.pop(context);
                  },
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: paths.isEmpty
                  ? const SellerPhoto(path: null)
                  : PageView.builder(
                      itemCount: paths.length,
                      onPageChanged: (value) => setState(() => photo = value),
                      itemBuilder: (context, index) => InteractiveViewer(
                        minScale: 1,
                        maxScale: 4,
                        child: SellerPhoto(
                          path: paths[index],
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
            ),
          ),
          if (paths.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                '${photo + 1} / ${paths.length}',
                textAlign: TextAlign.center,
              ),
            ),
          Text(
            '${row['name']}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'IQD ${row['price']}',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(sellerProductStatus(context, '${row['status']}')),
          const SizedBox(height: 16),
          Text('${row['description'] ?? ''}'),
          const SizedBox(height: 16),
          for (final entry in (row['details'] as Map? ?? {}).entries)
            if (['brand', 'colour', 'size', 'condition'].contains(entry.key))
              ListTile(
                title: Text('${entry.key}'),
                subtitle: Text('${entry.value}'),
              ),
        ],
      ),
    );
  }
}
