import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'photo_picker.dart' if (dart.library.html) 'photo_picker_web.dart';
import 'seller_language.dart';
import 'background_removal_service.dart';

class PhotoLayer {
  PhotoLayer(this.source)
    : id = '${DateTime.now().microsecondsSinceEpoch}-${serial++}';
  static int serial = 0;
  String id;
  Uint8List source;
  Uint8List? cutout;
  double x = 0, y = 0, scale = .8, rotation = 0, opacity = 1;
  bool cleaned = true;
  Uint8List get bytes => cleaned ? cutout ?? source : source;
  PhotoLayer copy({bool fresh = false}) {
    final result = PhotoLayer(source)
      ..cutout = cutout
      ..x = x
      ..y = y
      ..scale = scale
      ..rotation = rotation
      ..opacity = opacity
      ..cleaned = cleaned;
    if (!fresh) result.id = id;
    return result;
  }

  Map<String, dynamic> json() => {
    'id': id,
    'source': base64Encode(source),
    'cutout': cutout == null ? null : base64Encode(cutout!),
    'x': x,
    'y': y,
    'scale': scale,
    'rotation': rotation,
    'opacity': opacity,
    'cleaned': cleaned,
  };
  factory PhotoLayer.fromJson(Map<String, dynamic> j) =>
      PhotoLayer(base64Decode(j['source']))
        ..id = j['id']
        ..cutout = j['cutout'] == null ? null : base64Decode(j['cutout'])
        ..x = (j['x'] as num).toDouble()
        ..y = (j['y'] as num).toDouble()
        ..scale = (j['scale'] as num).toDouble()
        ..rotation = (j['rotation'] as num).toDouble()
        ..opacity = (j['opacity'] as num).toDouble()
        ..cleaned = j['cleaned'] as bool;
}

class ProductPhotoStudio extends StatefulWidget {
  const ProductPhotoStudio({super.key, required this.photo, this.draftKey});
  final ProductPhoto photo;
  final String? draftKey;
  @override
  State<ProductPhotoStudio> createState() => _ProductPhotoStudioState();
}

class _Snapshot {
  _Snapshot(this.layers, this.color, this.background, this.zoom);
  final List<PhotoLayer> layers;
  final Color color;
  final Uint8List? background;
  final double zoom;
}

class _ProductPhotoStudioState extends State<ProductPhotoStudio> {
  final canvasKey = GlobalKey();
  final layers = <PhotoLayer>[];
  final undo = <_Snapshot>[], redo = <_Snapshot>[];
  int selected = 0;
  bool busy = false, exporting = false;
  String? error;
  Color background = Colors.white;
  Uint8List? backgroundPhoto;
  double backgroundZoom = 1;
  PhotoLayer get active => layers[selected];
  ImageProvider boundedImage(Uint8List bytes) => ResizeImage(
    MemoryImage(bytes),
    width: 1600,
    height: 1600,
    policy: ResizeImagePolicy.fit,
  );
  String t(String en, String ar, String ku) =>
      switch (SellerLanguage.of(context).code) {
        'ar' => ar,
        'ckb' => ku,
        _ => en,
      };
  @override
  void initState() {
    super.initState();
    layers.add(PhotoLayer(widget.photo.bytes));
    if (widget.draftKey != null) {
      busy = true;
      restore();
    }
  }

  _Snapshot snapshot() => _Snapshot(
    layers.map((e) => e.copy()).toList(),
    background,
    backgroundPhoto,
    backgroundZoom,
  );
  void checkpoint() {
    undo.add(snapshot());
    if (undo.length > 20) undo.removeAt(0);
    redo.clear();
  }

  void edit(VoidCallback action) {
    if (busy) return;
    checkpoint();
    setState(action);
  }

  void history(bool back) {
    final from = back ? undo : redo, to = back ? redo : undo;
    if (from.isEmpty) return;
    to.add(snapshot());
    final s = from.removeLast();
    setState(() {
      layers
        ..clear()
        ..addAll(s.layers);
      selected = selected.clamp(0, layers.length - 1);
      background = s.color;
      backgroundPhoto = s.background;
      backgroundZoom = s.zoom;
    });
  }

  Future<void> restore() async {
    try {
      if (widget.draftKey == null) return;
      final raw = await SharedPreferencesAsync().getString(widget.draftKey!);
      if (raw == null || !mounted) return;
      final j = jsonDecode(raw);
      final restored = (j['layers'] as List)
          .map((e) => PhotoLayer.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (restored.isEmpty) return;
      setState(() {
        layers
          ..clear()
          ..addAll(restored);
        background = Color(j['color']);
        backgroundPhoto = j['background'] == null
            ? null
            : base64Decode(j['background']);
        backgroundZoom = (j['zoom'] as num).toDouble();
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Could not restore this draft. Original photo is available.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> saveDraft() async {
    if (widget.draftKey == null) return;
    await SharedPreferencesAsync().setString(
      widget.draftKey!,
      jsonEncode({
        'layers': layers.map((e) => e.json()).toList(),
        'color': background.toARGB32(),
        'background': backgroundPhoto == null
            ? null
            : base64Encode(backgroundPhoto!),
        'zoom': backgroundZoom,
      }),
    );
  }

  Future<void> acquire({bool replace = false, bool backdrop = false}) async {
    if (busy) return;
    setState(() => busy = true);
    final camera = backdrop
        ? false
        : await showModalBottomSheet<bool>(
            context: context,
            builder: (c) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.camera_alt_outlined),
                    title: Text(t('Take photo', 'التقاط صورة', 'وێنە بگرە')),
                    onTap: () => Navigator.pop(c, true),
                  ),
                  ListTile(
                    leading: const Icon(Icons.photo_library_outlined),
                    title: Text(
                      t(
                        'Choose from gallery',
                        'اختر من المعرض',
                        'لە گەلەری هەڵبژێرە',
                      ),
                    ),
                    onTap: () => Navigator.pop(c, false),
                  ),
                ],
              ),
            ),
          );
    if (!mounted) return;
    if (camera == null) {
      setState(() => busy = false);
      return;
    }
    try {
      final photo = await chooseProductPhoto(camera: camera);
      if (photo == null || !mounted) return;
      if (photo.bytes.length > 5242880) throw StateError('Photo exceeds 5 MB');
      if (!replace && !backdrop && layers.length >= 8) {
        throw StateError('Maximum 8 images');
      }
      // Validate and bound the decoded image dimensions before showing it.
      final codec = await ui.instantiateImageCodec(
        photo.bytes,
        targetWidth: 1600,
        targetHeight: 1600,
        allowUpscaling: false,
      );
      final frame = await codec.getNextFrame();
      frame.image.dispose();
      codec.dispose();
      if (!mounted) return;
      checkpoint();
      setState(() {
        if (backdrop) {
          backgroundPhoto = photo.bytes;
          backgroundZoom = 1;
        } else if (replace) {
          layers[selected] = PhotoLayer(photo.bytes);
        } else {
          layers.add(PhotoLayer(photo.bytes));
          selected = layers.length - 1;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'Could not open photo. Check permissions. Limit: 8 images, 5 MB each.',
            'تعذر فتح الصورة. تحقق من الأذونات. الحد 8 صور، 5 ميغابايت لكل صورة.',
            'وێنە نەکرایەوە. مۆڵەتەکان بپشکنە. زۆرترین ٨ وێنە، هەر یەک ٥ مێگابایت.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> clean() async {
    final layer = active;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final bytes = await BackgroundRemovalService().remove(layer.source);
      if (!mounted) return;
      checkpoint();
      setState(() {
        layer.cutout = bytes;
        layer.cleaned = true;
      });
    } on PlatformException catch (e) {
      if (mounted) setState(() => error = removalError(e.code));
    } catch (_) {
      if (mounted) setState(() => error = removalError('segment'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String removalError(String code) => switch (code) {
    'unsupported' => t(
      'Background removal needs iOS 17 or later on a real iPhone, or a supported Android device. You can keep editing.',
      'تتطلب إزالة الخلفية iOS 17 أو أحدث على آيفون حقيقي أو أندرويد مدعوم. يمكنك متابعة التحرير.',
      'لابردنی پاشبنەما پێویستی بە iOS 17 یان ئەندرۆیدی پشتگیریکراوە. دەتوانیت دەستکاری بەردەوام بکەیت.',
    ),
    'model_unavailable' => t(
      'The background model is not ready. Connect to the internet, wait for the download, then retry. Your photo is unchanged.',
      'النموذج غير جاهز. اتصل بالإنترنت وانتظر التنزيل ثم أعد المحاولة. لم تتغير صورتك.',
      'مۆدێلەکە ئامادە نییە. بە ئینتەرنێت پەیوەست بە و دووبارە هەوڵ بدە. وێنەکەت نەگۆڕاوە.',
    ),
    'no_subject' => t(
      'No clear product found. Try a photo with better lighting. You can keep editing.',
      'لم يتم العثور على منتج واضح. جرب إضاءة أفضل. يمكنك متابعة التحرير.',
      'کاڵایەکی ڕوون نەدۆزرایەوە. ڕووناکی باشتر تاقی بکەوە.',
    ),
    'timeout' => t(
      'Processing took too long. Your original is safe; try again.',
      'استغرقت المعالجة وقتاً طويلاً. الأصل محفوظ؛ أعد المحاولة.',
      'پرۆسەکە زۆری خایاند. وێنەی ئەسڵی پارێزراوە؛ دووبارە بکەوە.',
    ),
    _ => t(
      'Could not remove the background. Your original is safe; retry or keep editing.',
      'تعذرت إزالة الخلفية. الأصل محفوظ؛ أعد المحاولة أو تابع التحرير.',
      'پاشبنەما لابرا نەکرا. وێنەی ئەسڵی پارێزراوە؛ دووبارە بکەوە یان دەستکاری بکە.',
    ),
  };

  Future<Uint8List> renderComposition() async {
    for (final side in [1600, 1200, 900]) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final bounds = Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble());
      canvas.clipRect(bounds);
      canvas.drawRect(bounds, Paint()..color = background);
      final decoded = <ui.Image>[];
      Future<ui.Image> decode(Uint8List bytes) async {
        final codec = await ui.instantiateImageCodec(
          bytes,
          targetWidth: 1600,
          targetHeight: 1600,
          allowUpscaling: false,
        );
        try {
          final image = (await codec.getNextFrame()).image;
          decoded.add(image);
          return image;
        } finally {
          codec.dispose();
        }
      }

      ui.Picture? picture;
      ui.Image? output;
      try {
        if (backgroundPhoto != null) {
          final image = await decode(backgroundPhoto!);
          canvas.save();
          canvas.translate(side / 2, side / 2);
          canvas.scale(backgroundZoom);
          canvas.translate(-side / 2, -side / 2);
          paintImage(
            canvas: canvas,
            rect: bounds,
            image: image,
            fit: BoxFit.cover,
          );
          canvas.restore();
        }
        for (final layer in layers) {
          final image = await decode(layer.bytes);
          canvas.save();
          canvas.translate(side * (.5 + layer.x), side * (.5 + layer.y));
          canvas.rotate(layer.rotation);
          canvas.scale(layer.scale);
          paintImage(
            canvas: canvas,
            rect: Rect.fromCenter(
              center: Offset.zero,
              width: side.toDouble(),
              height: side.toDouble(),
            ),
            image: image,
            fit: BoxFit.contain,
            opacity: layer.opacity,
          );
          canvas.restore();
        }
        picture = recorder.endRecording();
        output = await picture.toImage(side, side);
        final data = await output.toByteData(format: ui.ImageByteFormat.png);
        if (data != null && data.lengthInBytes <= 5242880) {
          return data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
        }
      } finally {
        output?.dispose();
        (picture ?? recorder.endRecording()).dispose();
        for (final image in decoded) {
          image.dispose();
        }
      }
    }
    throw StateError('Composition exceeds the photo upload limit');
  }

  Future<void> save() async {
    if (busy) return;
    setState(() {
      busy = true;
      exporting = true;
      error = null;
    });
    try {
      final data = await renderComposition();
      // Local editable-draft storage must not prevent using a successfully rendered photo.
      try {
        await saveDraft();
      } catch (e) {
        debugPrint(
          'Photo studio draft could not be persisted: ${e.runtimeType}',
        );
      }
      if (!mounted) return;
      setState(() => busy = false);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) {
        Navigator.pop(context, ProductPhoto('product-studio.png', data));
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'Could not save. Your layers are still available; retry.',
            'تعذر الحفظ. صورك ما زالت متاحة؛ أعد المحاولة.',
            'پاشەکەوت نەکرا. وێنەکان ماون؛ دووبارە بکەوە.',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          exporting = false;
        });
      }
    }
  }

  Widget action(String label, IconData icon, VoidCallback? callback) =>
      IconButton(
        tooltip: label,
        onPressed: busy ? null : callback,
        icon: Icon(icon),
      );
  double startScale = 1, startRotation = 0, startX = 0, startY = 0;
  Offset start = Offset.zero;
  Widget layerView(int index, double side) {
    final layer = layers[index];
    return Positioned.fill(
      child: Transform.translate(
        offset: Offset(layer.x * side, layer.y * side),
        child: Transform.rotate(
          angle: layer.rotation,
          child: Transform.scale(
            scale: layer.scale,
            child: Center(
              child: GestureDetector(
                onTap: busy ? null : () => setState(() => selected = index),
                onScaleStart: busy
                    ? null
                    : (d) {
                        checkpoint();
                        setState(() => selected = index);
                        startScale = layer.scale;
                        startRotation = layer.rotation;
                        startX = layer.x;
                        startY = layer.y;
                        start = d.focalPoint;
                      },
                onScaleUpdate: busy
                    ? null
                    : (d) {
                        setState(() {
                          layer.scale = (startScale * d.scale).clamp(.15, 3);
                          layer.rotation = startRotation + d.rotation;
                          final delta = d.focalPoint - start;
                          layer.x = (startX + delta.dx / side).clamp(-.45, .45);
                          layer.y = (startY + delta.dy / side).clamp(-.45, .45);
                          if (layer.x.abs() < .02) layer.x = 0;
                          if (layer.y.abs() < .02) layer.y = 0;
                        });
                      },
                child: Stack(
                  alignment: Alignment.topRight,
                  children: [
                    Container(
                      foregroundDecoration: BoxDecoration(
                        border: Border.all(
                          color: !exporting && index == selected
                              ? Theme.of(context).colorScheme.primary
                              : Colors.transparent,
                          width: 1.5,
                        ),
                      ),
                      child: Opacity(
                        opacity: layer.opacity,
                        child: Image(
                          image: boundedImage(layer.bytes),
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                        ),
                      ),
                    ),
                    if (!exporting && index == selected)
                      Positioned(
                        bottom: 4,
                        left: 4,
                        child: GestureDetector(
                          onPanStart: busy ? null : (_) => checkpoint(),
                          onPanUpdate: busy
                              ? null
                              : (d) => setState(() {
                                  layer.scale =
                                      (layer.scale +
                                              (d.delta.dx + d.delta.dy) / side)
                                          .clamp(.15, 3);
                                }),
                          child: const Icon(
                            Icons.open_in_full,
                            size: 30,
                            color: Colors.deepPurple,
                          ),
                        ),
                      ),
                    if (!exporting && index == selected)
                      GestureDetector(
                        onPanStart: busy ? null : (_) => checkpoint(),
                        onPanUpdate: busy
                            ? null
                            : (d) => setState(
                                () => layer.rotation += d.delta.dx / 60,
                              ),
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            Icons.rotate_right,
                            color: Colors.deepPurple,
                            size: 30,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    onPopInvokedWithResult: (didPop, result) {
      if (didPop && !exporting) {
        saveDraft().catchError((Object _) {});
      }
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(t('Photo studio', 'استوديو الصور', 'ستۆدیۆی وێنە')),
        actions: [
          action('Undo', Icons.undo, undo.isEmpty ? null : () => history(true)),
          action(
            'Redo',
            Icons.redo,
            redo.isEmpty ? null : () => history(false),
          ),
          action('Save', Icons.check, save),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, box) => RepaintBoundary(
                    key: canvasKey,
                    child: ColoredBox(
                      color: background,
                      child: Stack(
                        clipBehavior: Clip.hardEdge,
                        fit: StackFit.expand,
                        children: [
                          if (backgroundPhoto != null)
                            Transform.scale(
                              scale: backgroundZoom,
                              child: Image(
                                image: boundedImage(backgroundPhoto!),
                                fit: BoxFit.cover,
                              ),
                            ),
                          for (var i = 0; i < layers.length; i++)
                            layerView(i, box.maxWidth),
                          if (!exporting && active.x == 0)
                            IgnorePointer(
                              child: Center(
                                child: Container(
                                  width: 1,
                                  color: Colors.deepPurple.withValues(
                                    alpha: .25,
                                  ),
                                ),
                              ),
                            ),
                          if (!exporting && active.y == 0)
                            IgnorePointer(
                              child: Center(
                                child: Container(
                                  height: 1,
                                  color: Colors.deepPurple.withValues(
                                    alpha: .25,
                                  ),
                                ),
                              ),
                            ),
                          if (!exporting)
                            Positioned(
                              top: 4,
                              left: 4,
                              child: IconButton(
                                tooltip: t(
                                  'Add image',
                                  'إضافة صورة',
                                  'زیادکردنی وێنە',
                                ),
                                onPressed: busy ? null : acquire,
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                ),
                                icon: const Icon(
                                  Icons.add_circle_outline,
                                  color: Colors.black,
                                  size: 28,
                                  shadows: [
                                    Shadow(color: Colors.white, blurRadius: 3),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t(
                'Pinch to resize and rotate · Drag to move',
                'كبّر ودوّر بإصبعين · اسحب للتحريك',
                'بە دوو پەنجە گەورە بکە و بسووڕێنە · ڕابکێشە',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                action(
                  'Replace',
                  Icons.swap_horiz,
                  () => acquire(replace: true),
                ),
                action(
                  'Duplicate',
                  Icons.copy,
                  layers.length >= 8
                      ? null
                      : () => edit(() {
                          layers.add(active.copy(fresh: true));
                          selected = layers.length - 1;
                        }),
                ),
                action(
                  'Delete',
                  Icons.delete_outline,
                  layers.length == 1
                      ? null
                      : () => edit(() {
                          layers.removeAt(selected);
                          selected = 0;
                        }),
                ),
                action(
                  'Bring forward',
                  Icons.flip_to_front,
                  selected == layers.length - 1
                      ? null
                      : () => edit(() {
                          final item = layers.removeAt(selected);
                          layers.insert(++selected, item);
                        }),
                ),
                action(
                  'Send backward',
                  Icons.flip_to_back,
                  selected == 0
                      ? null
                      : () => edit(() {
                          final item = layers.removeAt(selected);
                          layers.insert(--selected, item);
                        }),
                ),
                action(
                  'Reset transforms',
                  Icons.center_focus_strong,
                  () => edit(() {
                    active.x = 0;
                    active.y = 0;
                    active.rotation = 0;
                    active.scale = .8;
                    active.opacity = 1;
                  }),
                ),
              ],
            ),
            Row(
              children: [
                if (BackgroundRemovalService.supportedPlatform)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: busy ? null : clean,
                      icon: const Icon(Icons.auto_fix_high, size: 18),
                      label: Text(
                        t(
                          'Remove background',
                          'إزالة الخلفية',
                          'لابردنی پاشبنەما',
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : () => acquire(backdrop: true),
                    icon: const Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 18,
                    ),
                    label: Text(
                      t(
                        'Gallery background',
                        'خلفية من المعرض',
                        'پاشبنەمای گەلەری',
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (active.cutout != null)
              SwitchListTile(
                title: Text(
                  t('Cleaned image', 'الصورة المنظفة', 'وێنەی پاککراوە'),
                ),
                value: active.cleaned,
                onChanged: busy ? null : (v) => edit(() => active.cleaned = v),
              ),
            Row(
              children: [
                action(
                  'Rotate left',
                  Icons.rotate_left,
                  () => edit(() => active.rotation -= math.pi / 2),
                ),
                Expanded(
                  child: Slider(
                    value:
                        ((active.rotation + math.pi) % (2 * math.pi)) - math.pi,
                    min: -math.pi,
                    max: math.pi,
                    onChangeStart: (_) => checkpoint(),
                    onChanged: busy
                        ? null
                        : (v) => setState(() => active.rotation = v),
                  ),
                ),
                action(
                  'Rotate right',
                  Icons.rotate_right,
                  () => edit(() => active.rotation += math.pi / 2),
                ),
                action(
                  'Reset rotation',
                  Icons.restart_alt,
                  () => edit(() => active.rotation = 0),
                ),
              ],
            ),
            Slider(
              value: active.scale,
              min: .15,
              max: 3,
              label: '${active.scale.toStringAsFixed(2)}×',
              onChangeStart: (_) => checkpoint(),
              onChanged: busy ? null : (v) => setState(() => active.scale = v),
            ),
            Slider(
              value: active.opacity,
              label: '${(active.opacity * 100).round()}%',
              semanticFormatterCallback: (v) => 'Opacity ${(v * 100).round()}%',
              onChangeStart: (_) => checkpoint(),
              onChanged: busy
                  ? null
                  : (v) => setState(() => active.opacity = v),
            ),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final c in [
                  Colors.transparent,
                  Colors.white,
                  const Color(0xfff0f1f5),
                  const Color(0xfffff3e6),
                  const Color(0xffe9def8),
                  const Color(0xfffce1ec),
                  const Color(0xffdceefb),
                  const Color(0xffdfede2),
                  const Color(0xffe9d9c2),
                  const Color(0xff242936),
                  const Color(0xff14233e),
                ])
                  SizedBox.square(
                    dimension: 28,
                    child: Tooltip(
                      message: c == Colors.transparent
                          ? 'Transparent'
                          : 'Background',
                      child: InkWell(
                        onTap: busy
                            ? null
                            : () => edit(() {
                                background = c;
                                backgroundPhoto = null;
                              }),
                        child: Container(
                          decoration: BoxDecoration(
                            color: c,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: background == c && backgroundPhoto == null
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.grey,
                              width: 2,
                            ),
                          ),
                          child: c == Colors.transparent
                              ? const Icon(Icons.grid_on, size: 18)
                              : null,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (backgroundPhoto != null)
              Slider(
                value: backgroundZoom,
                min: 1,
                max: 3,
                onChangeStart: (_) => checkpoint(),
                onChanged: busy
                    ? null
                    : (v) => setState(() => backgroundZoom = v),
              ),
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: busy ? null : save,
              child: Text(
                t(
                  'Use this photo',
                  'استخدم هذه الصورة',
                  'ئەم وێنەیە بەکاربهێنە',
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
