import 'package:flutter/material.dart';
import '../main.dart' show ProductImage;
import '../core/strings.dart';
import 'product_magnifier.dart';

class ProductGallery extends StatefulWidget {
  const ProductGallery({
    super.key,
    required this.images,
    required this.language,
  });
  final List<String> images;
  final String language;
  @override
  State<ProductGallery> createState() => _ProductGalleryState();
}

class _ProductGalleryState extends State<ProductGallery> {
  final controller = PageController();
  int index = 0;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Stack(
          children: [
            Positioned.fill(
              child: PageView.builder(
                controller: controller,
                itemCount: widget.images.length,
                onPageChanged: (value) => setState(() => index = value),
                itemBuilder: (context, i) => ProductMagnifier(
                  url: widget.images[i],
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _PhotoViewer(
                        images: widget.images,
                        initial: i,
                        language: widget.language,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              start: 12,
              bottom: 12,
              child: IgnorePointer(
                child: Chip(
                  avatar: const Icon(Icons.zoom_in, size: 18),
                  label: Text('${index + 1} / ${widget.images.length}'),
                ),
              ),
            ),
          ],
        ),
      ),
      if (widget.images.length > 1)
        SizedBox(
          height: 64,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 6),
            scrollDirection: Axis.horizontal,
            itemCount: widget.images.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) => Semantics(
              selected: index == i,
              button: true,
              label:
                  '${tr(widget.language, 'productPhoto')} ${i + 1} / ${widget.images.length}',
              child: InkWell(
                onTap: () => MediaQuery.disableAnimationsOf(context)
                    ? controller.jumpToPage(i)
                    : controller.animateToPage(
                        i,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      ),
                child: Container(
                  width: 52,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      width: index == i ? 2 : 1,
                      color: index == i
                          ? Theme.of(context).colorScheme.primary
                          : Colors.black12,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: ProductImage(
                      url: widget.images[i],
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({
    required this.images,
    required this.initial,
    required this.language,
  });
  final List<String> images;
  final int initial;
  final String language;
  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final pages = PageController(initialPage: widget.initial);
  late int index = widget.initial;
  bool zoomed = false;
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      leading: CloseButton(onPressed: () => Navigator.pop(context)),
      title: Text('${index + 1} / ${widget.images.length}'),
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: pages,
              physics: zoomed ? const NeverScrollableScrollPhysics() : null,
              itemCount: widget.images.length,
              onPageChanged: (value) => setState(() {
                index = value;
                zoomed = false;
              }),
              itemBuilder: (_, i) => _ZoomPhoto(
                url: widget.images[i],
                onZoom: (value) {
                  if (zoomed != value) setState(() => zoomed = value);
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              tr(widget.language, 'swipeZoom'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ZoomPhoto extends StatefulWidget {
  const _ZoomPhoto({required this.url, required this.onZoom});
  final String url;
  final ValueChanged<bool> onZoom;
  @override
  State<_ZoomPhoto> createState() => _ZoomPhotoState();
}

class _ZoomPhotoState extends State<_ZoomPhoto> {
  final transform = TransformationController();
  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTap: () {
      final zoom = transform.value.getMaxScaleOnAxis() <= 1.01;
      transform.value = zoom
          ? (Matrix4.identity()..scaleByDouble(2.5, 2.5, 1, 1))
          : Matrix4.identity();
      widget.onZoom(zoom);
    },
    child: InteractiveViewer(
      transformationController: transform,
      minScale: 1,
      maxScale: 5,
      onInteractionUpdate: (_) =>
          widget.onZoom(transform.value.getMaxScaleOnAxis() > 1.01),
      onInteractionEnd: (_) =>
          widget.onZoom(transform.value.getMaxScaleOnAxis() > 1.01),
      child: SizedBox.expand(child: ProductImage(url: widget.url)),
    ),
  );
}
