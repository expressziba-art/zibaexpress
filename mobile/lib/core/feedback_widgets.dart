import 'catalog_layout.dart';
import 'package:flutter/material.dart';
import 'brand.dart';
import 'strings.dart';

class LoadFailure extends StatelessWidget {
  final String language;
  final VoidCallback retry;
  const LoadFailure({super.key, required this.language, required this.retry});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.cloud_off_outlined, size: 30, color: Brand.muted),
        const SizedBox(height: 8),
        Text(
          tr(language, 'networkHelp'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13),
        ),
        TextButton.icon(
          onPressed: retry,
          icon: const Icon(Icons.refresh, size: 18),
          label: Text(tr(language, 'retry')),
        ),
      ],
    ),
  );
}

class CatalogPlaceholder extends StatelessWidget {
  const CatalogPlaceholder({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: tr(Localizations.localeOf(context).languageCode, 'loadingProducts'),
    child: LayoutBuilder(
      builder: (context, size) {
        final layout = CatalogLayout(
          size.maxWidth,
          MediaQuery.textScalerOf(context),
        );
        final columns = layout.columns;
        return ExcludeSemantics(
          child: GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: columns,
            crossAxisSpacing: layout.gap,
            mainAxisSpacing: layout.gap,
            mainAxisExtent: layout.extent,
            children: List.generate(
              columns * 2,
              (i) => Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xffeeedf3),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    for (final width in [1.0, .7, .45])
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: FractionallySizedBox(
                          widthFactor: width,
                          child: Container(
                            height: 10,
                            color: const Color(0xffeeedf3),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class ProductDetailsPlaceholder extends StatelessWidget {
  const ProductDetailsPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    const photo = AspectRatio(aspectRatio: 1, child: _SkeletonBlock());
    final description = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final width in [.42, .93, .75, .36, .6])
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FractionallySizedBox(
              widthFactor: width,
              child: const SizedBox(height: 16, child: _SkeletonBlock()),
            ),
          ),
      ],
    );
    return Semantics(
      label: tr(
        Localizations.localeOf(context).languageCode,
        'loadingProducts',
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: LayoutBuilder(
              builder: (_, size) => size.maxWidth > 760
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Expanded(child: photo),
                        const SizedBox(width: 34),
                        Expanded(child: description),
                      ],
                    )
                  : Column(children: [photo, description]),
            ),
          ),
        ),
      ),
    );
  }
}

class _SkeletonBlock extends StatelessWidget {
  const _SkeletonBlock();
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xffeeedf3),
      borderRadius: BorderRadius.circular(12),
    ),
  );
}
