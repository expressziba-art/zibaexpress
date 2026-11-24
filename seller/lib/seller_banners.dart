import 'dart:async';
import 'package:flutter/material.dart';
import 'seller_auth.dart';
import 'seller_language.dart';

class SellerBanners extends StatefulWidget {
  const SellerBanners({super.key});
  @override
  State<SellerBanners> createState() => _SellerBannersState();
}
class _SellerBannersState extends State<SellerBanners> {
  List<Map<String, dynamic>> rows = [];
  bool failed = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
  }
  Future<void> refresh() async {
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      final result = await db.from('banners').select().eq('placement', 'sellers')
          .eq('active', true).isFilter('deleted_at', null)
          .lte('starts_at', now).gte('ends_at', now)
          .order('starts_at', ascending: false).limit(10);
      if (mounted) setState(() { rows = result; failed = false; });
    } catch (_) { if (mounted) setState(() { rows = []; failed = true; }); }
  }
  @override
  void dispose() { timer?.cancel(); super.dispose(); }
  String copy(dynamic value, String language) => value is Map
      ? (value[language]?.toString().trim().isNotEmpty == true ? value[language] : value['en'])?.toString() ?? ''
      : value?.toString() ?? '';
  @override
  Widget build(BuildContext context) {
    final language = SellerLanguage.of(context).code;
    if (failed) return TextButton(onPressed: refresh, child: Text(language == 'ar' ? 'إعادة تحميل الإعلانات' : language == 'ckb' ? 'ڕیکلامەکان دووبارە بار بکەوە' : 'Retry announcements'));
    if (rows.isEmpty) return const SizedBox.shrink();
    return SizedBox(height: 180, child: PageView(children: rows.map((row) {
      final photo = row['image_url']?.toString() ?? '';
      final background = row['layout'] == 'background';
      final colors = switch (row['gradient']) {
        'sunset' => [const Color(0xff7c2349), const Color(0xffb95617)],
        'ocean' => [const Color(0xff102e65), const Color(0xff087580)],
        'emerald' => [const Color(0xff103f38), const Color(0xff397326)],
        'midnight' => [const Color(0xff101b35), const Color(0xff5d397e)],
        'rose' => [const Color(0xff681d4a), const Color(0xffa63f5a)],
        _ => [const Color(0xff48209b), const Color(0xff8750ce)],
      };
      return Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: ClipRRect(
        borderRadius: BorderRadius.circular(20), child: Material(child: InkWell(
          onTap: () => showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (_) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(copy(row['title'], language), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12), Text(copy(row['subtitle'], language)),
            if (photo.isNotEmpty) Image.network(photo, errorBuilder: (_, _, _) => const SizedBox.shrink()),
          ])))),
          child: LayoutBuilder(builder: (context, box) => Stack(fit: StackFit.expand, children: [
            DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: colors))),
            if (photo.isNotEmpty) Positioned(right: 0, top: 0, bottom: 0, width: box.maxWidth * (background ? 1 : .5), child: Image.network(photo,
              fit: row['image_fit'] == 'contain' ? BoxFit.contain : BoxFit.cover,
              alignment: Alignment(((row['image_position_x'] as num?)?.toDouble() ?? 50)/50-1, ((row['image_position_y'] as num?)?.toDouble() ?? 50)/50-1),
              errorBuilder: (_, _, _) => const SizedBox.shrink())),
            if (background && photo.isNotEmpty) const ColoredBox(color: Color(0x88000000)),
            Positioned(left: 16, top: 14, bottom: 14, width: box.maxWidth * (photo.isNotEmpty && !background ? .5 : 1) - 32,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (copy(row['eyebrow'], language).isNotEmpty) Text(copy(row['eyebrow'], language), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                Text(copy(row['title'], language), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                if (copy(row['subtitle'], language).isNotEmpty) Text(copy(row['subtitle'], language), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12)),
                if (copy(row['cta_label'], language).isNotEmpty) Text(copy(row['cta_label'], language), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ])),
          ])),
        ))));
    }).toList()));
  }
}
