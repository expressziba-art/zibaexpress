import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../main.dart' show ProductImage;

/// A photo-only lens that follows a held finger without intercepting gestures.
class ProductMagnifier extends StatefulWidget {
  const ProductMagnifier({super.key, required this.url, this.onTap});
  final String url;
  final VoidCallback? onTap;
  @override
  State<ProductMagnifier> createState() => _ProductMagnifierState();
}

class _ProductMagnifierState extends State<ProductMagnifier> {
  final photoKey = GlobalKey();
  OverlayEntry? lens;
  Offset finger = Offset.zero;

  void hide() {
    lens?.remove();
    lens?.dispose();
    lens = null;
  }

  void show(Offset position) {
    finger = position;
    hide();
    lens = OverlayEntry(
      builder: (context) {
        final source =
            photoKey.currentContext?.findRenderObject() as RenderBox?;
        final overlay =
            Overlay.of(
                  this.context,
                  rootOverlay: true,
                ).context.findRenderObject()
                as RenderBox?;
        if (source == null || overlay == null || !source.hasSize) {
          return const SizedBox.shrink();
        }
        final point = source.globalToLocal(finger);
        final anchor = overlay.globalToLocal(finger);
        final safe = MediaQuery.paddingOf(context);
        final side = math.min(160.0, overlay.size.width - 24);
        final left = (anchor.dx - side / 2).clamp(
          12.0,
          math.max(12.0, overlay.size.width - side - 12),
        );
        final top = (anchor.dy - side - 28).clamp(
          safe.top + 8,
          math.max(safe.top + 8, overlay.size.height - side - safe.bottom - 8),
        );
        const zoom = 3.5;
        return Positioned(
          left: left.toDouble(),
          top: top.toDouble(),
          width: side,
          height: side,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x55000000),
                      blurRadius: 22,
                      offset: Offset(0, 7),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Stack(
                    key: const ValueKey('product-magnifier-lens'),
                    children: [
                      const Positioned.fill(
                        child: ColoredBox(color: Colors.white),
                      ),
                      Positioned(
                        left:
                            side / 2 -
                            point.dx.clamp(0, source.size.width) * zoom,
                        top:
                            side / 2 -
                            point.dy.clamp(0, source.size.height) * zoom,
                        width: source.size.width * zoom,
                        height: source.size.height * zoom,
                        child: ProductImage(url: widget.url, fit: BoxFit.cover),
                      ),
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.white, width: 3),
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    Overlay.of(context, rootOverlay: true).insert(lens!);
  }

  @override
  void dispose() {
    hide();
    super.dispose();
  }

  @override
  void deactivate() {
    hide();
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: photoKey,
    behavior: HitTestBehavior.opaque,
    onTap: widget.onTap,
    onLongPressStart: (details) => show(details.globalPosition),
    onLongPressMoveUpdate: (details) {
      finger = details.globalPosition;
      lens?.markNeedsBuild();
    },
    onLongPressEnd: (_) => hide(),
    onLongPressCancel: hide,
    child: ProductImage(url: widget.url, fit: BoxFit.cover),
  );
}
