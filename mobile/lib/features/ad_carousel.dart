import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/appearance.dart';
import '../core/store.dart';
import '../core/strings.dart';

const bannerGradients = <String, List<Color>>{
  'purple': [Color(0xff48209b), Color(0xff6528d7), Color(0xff8750ce)],
  'sunset': [Color(0xff7c2349), Color(0xffb83e35), Color(0xffb95617)],
  'ocean': [Color(0xff102e65), Color(0xff19519e), Color(0xff087580)],
  'emerald': [Color(0xff103f38), Color(0xff176953), Color(0xff397326)],
  'midnight': [Color(0xff101b35), Color(0xff303b68), Color(0xff5d397e)],
  'rose': [Color(0xff681d4a), Color(0xff993466), Color(0xffa63f5a)],
};

String bannerCopy(dynamic value, String language) {
  final translated = localized(value, language).trim();
  return translated.isNotEmpty ? translated : localized(value, 'en').trim();
}

class EmptyScreenBanner extends ConsumerWidget {
  final String placement, language;
  final ValueChanged<String?> onOpen;
  final VoidCallback onOffers;
  const EmptyScreenBanner({
    super.key,
    required this.placement,
    required this.language,
    required this.onOpen,
    required this.onOffers,
  });
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final banners = ref
        .watch(emptyScreenBannersProvider(placement))
        .asData
        ?.value;
    if (banners == null || banners.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: AdCarousel(
        banners: banners,
        language: language,
        onOpen: onOpen,
        onOffers: onOffers,
      ),
    );
  }
}

class AdCarousel extends StatefulWidget {
  final bool edgeToEdge;
  final List<Json> banners;
  final String language;
  final ValueChanged<String?> onOpen;
  final VoidCallback? onOffers;
  const AdCarousel({
    super.key,
    this.edgeToEdge = false,
    required this.banners,
    required this.language,
    required this.onOpen,
    this.onOffers,
  });
  @override
  State<AdCarousel> createState() => _AdCarouselState();
}

class _AdCarouselState extends State<AdCarousel> {
  final controller = PageController();
  Timer? timer;
  int page = 0;
  bool paused = false;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted ||
          paused ||
          widget.banners.length < 2 ||
          !controller.hasClients ||
          MediaQuery.of(context).disableAnimations) {
        return;
      }
      controller.animateToPage(
        (page + 1) % widget.banners.length,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AdCarousel old) {
    super.didUpdateWidget(old);
    if (page >= (widget.banners.isEmpty ? 1 : widget.banners.length)) {
      page = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && controller.hasClients) controller.jumpToPage(0);
      });
    }
  }

  void go(int value) {
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpToPage(value);
      return;
    }
    controller.animateToPage(
      value,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final l = widget.language;
    final rows = widget.banners.isEmpty ? <Json>[{}] : widget.banners;
    final wide = MediaQuery.sizeOf(context).width >= 760;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: wide ? 200 : 164,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(widget.edgeToEdge ? 0 : 20),
            child: PageView.builder(
              controller: controller,
              itemCount: rows.length,
              onPageChanged: (v) => setState(() => page = v),
              itemBuilder: (c, i) {
                final row = rows[i];
                final photo = row['image_url'] as String? ?? '';
                final background = row['layout'] == 'background';
                final badge = bannerCopy(
                  row['eyebrow'] ?? <String, dynamic>{},
                  l,
                );
                final cta = bannerCopy(
                  row['cta_label'] ?? <String, dynamic>{},
                  l,
                );
                final title = row.isEmpty
                    ? tr(l, 'adFallbackTitle')
                    : bannerCopy(row['title'], l);
                final subtitle = row.isEmpty
                    ? tr(l, 'adFallbackSubtitle')
                    : bannerCopy(row['subtitle'] ?? <String, dynamic>{}, l);
                return LayoutBuilder(
                  builder: (context, constraints) => Semantics(
                    label: '${tr(l, 'advertisement')} ${i + 1}/${rows.length}',
                    child: Material(
                      color: Theme.of(context).colorScheme.primary,
                      child: InkWell(
                        onTap: () {
                          if (row['destination'] == 'offers' &&
                              widget.onOffers != null) {
                            widget.onOffers!();
                          } else {
                            widget.onOpen(row['category_id'] as String?);
                          }
                        },
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            DecoratedBox(
                              key: const ValueKey('banner-gradient'),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    palette.bar.computeLuminance() > .5
                                        ? palette.primary
                                        : palette.bar,
                                    palette.primary,
                                  ],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                              ),
                            ),
                            if (photo.isNotEmpty)
                              Positioned(
                                key: const ValueKey('banner-right-image'),
                                right: 0,
                                top: 0,
                                bottom: 0,
                                width:
                                    constraints.maxWidth *
                                    (background ? 1 : .5),
                                child: Image.network(
                                  photo,
                                  fit: row['image_fit'] == 'contain'
                                      ? BoxFit.contain
                                      : BoxFit.cover,
                                  alignment: Alignment(
                                    ((row['image_position_x'] as num?)
                                                    ?.toDouble() ??
                                                50) /
                                            50 -
                                        1,
                                    ((row['image_position_y'] as num?)
                                                    ?.toDouble() ??
                                                50) /
                                            50 -
                                        1,
                                  ),
                                  webHtmlElementStrategy:
                                      WebHtmlElementStrategy.fallback,
                                  errorBuilder: (_, _, _) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            if (photo.isNotEmpty && background)
                              const Positioned.fill(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xcc000000),
                                        Color(0x33000000),
                                      ],
                                      begin: Alignment.centerLeft,
                                      end: Alignment.centerRight,
                                    ),
                                  ),
                                ),
                              ),
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                wide ? 24 : 16,
                                wide ? 24 : 16,
                                photo.isNotEmpty
                                    ? constraints.maxWidth *
                                              (background ? .35 : .5) +
                                          12
                                    : (wide ? 24 : 16),
                                wide ? 24 : 16,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          badge.isEmpty
                                              ? tr(
                                                  l,
                                                  'advertisement',
                                                ).toUpperCase()
                                              : badge,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            letterSpacing: 1.2,
                                            color: Color(0xffe9ddff),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Flexible(
                                          child: Text(
                                            title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: wide ? 26 : 20,
                                              height: 1.15,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        if (subtitle.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            subtitle,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Color(0xfff1eaff),
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 10),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                cta.isEmpty
                                                    ? tr(l, 'shopNow')
                                                    : cta,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            const Icon(
                                              Icons.arrow_forward,
                                              size: 16,
                                              color: Colors.white,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (photo.isEmpty && wide) ...[
                                    const SizedBox(width: 20),
                                    const Icon(
                                      Icons.shopping_bag_outlined,
                                      size: 76,
                                      color: Color(0x66ffffff),
                                    ),
                                  ],
                                ],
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
          ),
        ),
        if (rows.length > 1)
          SizedBox(
            height: 36,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: tr(l, 'previousAd'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => go((page - 1 + rows.length) % rows.length),
                  icon: const Icon(Icons.chevron_left, size: 18),
                ),
                for (var i = 0; i < rows.length; i++)
                  Semantics(
                    selected: page == i,
                    button: true,
                    label: '${tr(l, 'advertisement')} ${i + 1}',
                    child: InkWell(
                      onTap: () => go(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 12,
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: page == i ? 20 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: page == i
                                ? Theme.of(context).colorScheme.primary
                                : const Color(0xffd4c6ef),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: tr(l, 'nextAd'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => go((page + 1) % rows.length),
                  icon: const Icon(Icons.chevron_right, size: 18),
                ),
                IconButton(
                  tooltip: tr(l, paused ? 'playAds' : 'pauseAds'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => paused = !paused),
                  icon: Icon(paused ? Icons.play_arrow : Icons.pause, size: 18),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
