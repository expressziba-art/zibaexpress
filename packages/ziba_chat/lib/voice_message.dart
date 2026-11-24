import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'chat_drafts.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'ziba_chat.dart' show chatText;

Uint8List voiceWav(Uint8List pcm) {
  final length = (pcm.length.clamp(0, 3840000) ~/ 2) * 2;
  final bytes = Uint8List(44 + length), d = ByteData.view(bytes.buffer);
  void word(int offset, String s) =>
      bytes.setRange(offset, offset + s.length, s.codeUnits);
  word(0, 'RIFF');
  d.setUint32(4, 36 + length, Endian.little);
  word(8, 'WAVE');
  word(12, 'fmt ');
  d.setUint32(16, 16, Endian.little);
  d.setUint16(20, 1, Endian.little);
  d.setUint16(22, 1, Endian.little);
  d.setUint32(24, 16000, Endian.little);
  d.setUint32(28, 32000, Endian.little);
  d.setUint16(32, 2, Endian.little);
  d.setUint16(34, 16, Endian.little);
  word(36, 'data');
  d.setUint32(40, length, Endian.little);
  bytes.setRange(44, 44 + length, pcm);
  return bytes;
}

class VoiceComposer extends StatefulWidget {
  const VoiceComposer({
    super.key,
    required this.client,
    required this.conversation,
    required this.language,
    required this.textComposer,
    required this.onSent,
    this.enabled = true,
    this.hasMessage = false,
    this.sendLabel = "Send",
    this.sendingText = false,
    required this.onSendText,
  });
  final SupabaseClient client;
  final String conversation, language;
  final Widget textComposer;
  final VoidCallback onSent;
  final bool enabled, hasMessage, sendingText;
  final String sendLabel;
  final VoidCallback onSendText;
  @override
  State<VoiceComposer> createState() => _VoiceComposerState();
}

class _VoiceComposerState extends State<VoiceComposer>
    with WidgetsBindingObserver {
  final recorder = AudioRecorder(),
      player = AudioPlayer(),
      buffer = BytesBuilder(copy: false);
  String operation = const Uuid().v4();
  late final drafts = ChatDraftStore(
    'zibaexpress',
    widget.client.auth.currentUser?.id ?? 'guest',
    widget.conversation,
    kind: 'voice',
  );
  bool restoring = true, held = false;
  Future<void> restore() async {
    try {
      final data = await drafts.read();
      if (!mounted) return;
      if (data != null) {
        audio = base64Decode(data['audio']);
        operation = data['operation'];
        attempted = data['attempted'] == true;
        seconds = ((audio!.length - 44) / 32000).floor();
      }
    } catch (_) {
      if (mounted)
        error = t(
          'Could not restore recording.',
          'تعذرت استعادة التسجيل.',
          'تۆمارەکە نەگەڕایەوە.',
        );
    } finally {
      if (mounted) setState(() => restoring = false);
    }
  }

  Future<void> saveRecording() async {
    await drafts.write(
      audio == null
          ? null
          : {
              'audio': base64Encode(audio!),
              'operation': operation,
              'attempted': attempted,
            },
    );
  }

  Timer? timer;
  StreamSubscription<Uint8List>? stream;
  bool recording = false, busy = false, uploaded = false, attempted = false;
  int seconds = 0, byteCount = 0;
  Uint8List? audio;
  String? error;
  String t(String a, String b, String c) => chatText(widget.language, a, b, c);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    restore();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && recording) stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    stream?.cancel();
    recorder.dispose();
    player.dispose();
    super.dispose();
  }

  Future<void> start() async {
    if (busy || recording || restoring || audio != null || !widget.enabled)
      return;
    setState(() => busy = true);
    try {
      if (!await recorder.hasPermission()) throw StateError('permission');
      if (!mounted || !held) return;
      final data = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      if (!mounted || !held) {
        await recorder.stop();
        return;
      }
      setState(() {
        recording = true;
        seconds = 0;
        error = null;
      });
      stream = data.listen(
        (chunk) {
          final remaining = 3840000 - byteCount;
          if (remaining > 0) {
            final take = chunk.length < remaining ? chunk.length : remaining;
            buffer.add(chunk.sublist(0, take));
            byteCount += take;
          }
          if (byteCount >= 3840000) stop();
        },
        onError: (_) {
          stop();
        },
      );
      timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => seconds++);
        if (seconds >= 120) stop();
      });
    } catch (_) {
      if (mounted)
        setState(
          () => error = t(
            'Could not record. Allow microphone access and retry.',
            'تعذر التسجيل. اسمح باستخدام الميكروفون وحاول مجدداً.',
            'نەتوانرا تۆمار بکرێت. ڕێگە بە مایکرۆفۆن بدە و دووبارە هەوڵ بدە.',
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> stop() async {
    if (!recording) return;
    setState(() {
      recording = false;
      busy = true;
    });
    timer?.cancel();
    try {
      await recorder.stop();
      await stream?.cancel();
      final pcm = buffer.takeBytes();
      if (mounted)
        setState(() {
          audio = pcm.length >= 3200 ? voiceWav(pcm) : null;
          byteCount = 0;
        });
      await saveRecording();
    } catch (_) {
      if (mounted)
        setState(
          () => error = t(
            'Recording failed. Try again.',
            'فشل التسجيل. حاول مجدداً.',
            'تۆمارکردن سەرکەوتوو نەبوو.',
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> send() async {
    if (busy || audio == null) return;
    setState(() {
      busy = true;
      attempted = true;
      error = null;
    });
    final path =
        '${widget.conversation}/${widget.client.auth.currentUser!.id}/$operation.wav';
    try {
      await saveRecording();
      await player.stop();
      if (!uploaded) {
        try {
          await widget.client.storage
              .from('chat-voice')
              .uploadBinary(
                path,
                audio!,
                fileOptions: const FileOptions(contentType: 'audio/wav'),
              )
              .timeout(const Duration(seconds: 30));
        } catch (_) {
          final existing = await widget.client.storage
              .from('chat-voice')
              .download(path)
              .timeout(const Duration(seconds: 20));
          if (existing.length != audio!.length) rethrow;
          for (var i = 0; i < existing.length; i++) {
            if (existing[i] != audio![i]) rethrow;
          }
        }
        uploaded = true;
      }
      await widget.client
          .rpc(
            'send_product_voice',
            params: {
              'p_conversation': widget.conversation,
              'p_client': operation,
              'p_path': path,
              'p_seconds': (audio!.length - 44) / 32000,
            },
          )
          .timeout(const Duration(seconds: 20));
      await drafts.write(null);
      if (mounted) {
        setState(() {
          audio = null;
          seconds = 0;
          uploaded = false;
          attempted = false;
          operation = const Uuid().v4();
        });
        widget.onSent();
      }
    } catch (_) {
      if (mounted)
        setState(
          () => error = t(
            'Not sent. Retry keeps the same recording.',
            'لم ترسل. إعادة المحاولة تحتفظ بنفس التسجيل.',
            'نەنێردرا. هەوڵدانەوە هەمان تۆمار دەپارێزێت.',
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> discard() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await player.stop();
      await drafts.write(null);
      if (mounted)
        setState(() {
          audio = null;
          seconds = 0;
          uploaded = false;
          attempted = false;
          error = null;
          operation = const Uuid().v4();
        });
    } catch (_) {
      if (mounted)
        setState(
          () => error = t(
            'Could not delete. Retry.',
            'تعذر الحذف. حاول مجدداً.',
            'سڕینەوە سەرکەوتوو نەبوو.',
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void release() {
    held = false;
    if (recording) stop();
  }

  @override
  Widget build(BuildContext context) {
    final active = recording || busy || audio != null;
    final label = t(
      'Hold to record',
      'اضغط مطولاً للتسجيل',
      'بۆ تۆمارکردن پەنجە ڕابگرە',
    );
    return PopScope(
      canPop: !recording && !busy,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: active
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: audio != null
                                    ? FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
                                        ),
                                      )
                                    : Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            recording
                                                ? t(
                                                    'Recording…',
                                                    'جارٍ التسجيل…',
                                                    'تۆمار دەکرێت…',
                                                  )
                                                : t(
                                                    'Please wait…',
                                                    'يرجى الانتظار…',
                                                    'چاوەڕێ بکە…',
                                                  ),
                                            style: TextStyle(
                                              color: recording
                                                  ? Theme.of(
                                                      context,
                                                    ).colorScheme.error
                                                  : null,
                                            ),
                                          ),
                                          Text(
                                            '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')} / 2:00',
                                          ),
                                        ],
                                      ),
                              ),
                              if (audio != null) ...[
                                IconButton(
                                  tooltip: t('Listen', 'استماع', 'گوێگرتن'),
                                  onPressed: busy
                                      ? null
                                      : () async {
                                          try {
                                            await VoiceAudioFocus.claim(player);
                                            await player.play(
                                              BytesSource(
                                                audio!,
                                                mimeType: 'audio/wav',
                                              ),
                                            );
                                          } catch (_) {
                                            if (mounted)
                                              setState(
                                                () => error = t(
                                                  'Playback failed',
                                                  'تعذر التشغيل',
                                                  'لێدان سەرکەوتوو نەبوو',
                                                ),
                                              );
                                          }
                                        },
                                  icon: const Icon(Icons.play_arrow_rounded),
                                ),
                                IconButton(
                                  tooltip: t('Delete', 'حذف', 'سڕینەوە'),
                                  onPressed: busy ? null : discard,
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                  ),
                                ),
                                IconButton(
                                  tooltip: t('Send', 'إرسال', 'ناردن'),
                                  onPressed: busy ? null : send,
                                  color: Theme.of(context).colorScheme.primary,
                                  icon: busy
                                      ? SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.send_rounded),
                                ),
                              ],
                            ],
                          ),
                        )
                      : widget.textComposer,
                ),
                const SizedBox(width: 6),
                Semantics(
                  label: !active && widget.hasMessage
                      ? widget.sendLabel
                      : label,
                  button: true,
                  child: Tooltip(
                    message: !active && widget.hasMessage
                        ? widget.sendLabel
                        : label,
                    child: Listener(
                      onPointerUp: (_) => release(),
                      onPointerCancel: (_) => release(),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.sendingText || busy || restoring
                            ? null
                            : !active && widget.hasMessage
                            ? widget.onSendText
                            : recording
                            ? release
                            : () {
                                held = true;
                                start();
                              },
                        onLongPressStart:
                            widget.enabled &&
                                !restoring &&
                                !busy &&
                                audio == null &&
                                !widget.hasMessage
                            ? (_) {
                                held = true;
                                start();
                              }
                            : null,
                        onLongPressEnd: (_) => release(),
                        onLongPressCancel: release,
                        child: AnimatedScale(
                          scale: recording ? 0.94 : 1,
                          duration: const Duration(milliseconds: 100),
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                            child: widget.sendingText
                                ? Padding(
                                    padding: const EdgeInsets.all(17),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onPrimary,
                                    ),
                                  )
                                : Icon(
                                    !active && widget.hasMessage
                                        ? Icons.send_rounded
                                        : recording
                                        ? Icons.mic
                                        : Icons.mic_none,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onPrimary,
                                    size: 29,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (error != null)
            Padding(padding: const EdgeInsets.all(8), child: Text(error!)),
        ],
      ),
    );
  }
}

class VoiceMessageBubble extends StatefulWidget {
  const VoiceMessageBubble({
    super.key,
    required this.client,
    required this.path,
    required this.seconds,
    required this.language,
    required this.mine,
    required this.timestamp,
    required this.read,
  });
  final SupabaseClient client;
  final String path, language;
  final num seconds;
  final bool mine, read;
  String? get avatarUrl => mine
      ? (client.auth.currentUser?.userMetadata?["avatar_url"] as String?)
      : null;
  final String timestamp;
  @override
  State<VoiceMessageBubble> createState() => _VoicePlaybackState();
}

class _VoicePlaybackState extends State<VoiceMessageBubble> {
  final player = AudioPlayer();
  List<double>? waveform;
  late Future<void> waveLoad;
  Future<void> loadWave() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key =
          'chat.wave.v1.${widget.client.auth.currentUser?.id}.${widget.path}';
      final cached = prefs.getString(key);
      if (cached != null) {
        try {
          final values = (jsonDecode(cached) as List)
              .cast<num>()
              .map((v) => v.toDouble())
              .toList();
          if (values.length == 48 &&
              values.every((v) => v.isFinite && v >= 0 && v <= 1)) {
            if (mounted) setState(() => waveform = values);
            return;
          }
        } catch (_) {
          /* Recompute invalid cache from the original audio. */
        }
      }
      final data = await widget.client.storage
          .from("chat-voice")
          .download(widget.path)
          .timeout(const Duration(seconds: 20));
      final samples = await compute(decodeVoicePeaks, data);
      await prefs.setString(key, jsonEncode(samples));
      if (mounted) setState(() => waveform = samples);
    } catch (_) {
      if (mounted)
        setState(
          () => error = t(
            "Audio unavailable. Tap play to retry.",
            "الصوت غير متاح. أعد المحاولة.",
            "دەنگ بەردەست نییە. دووبارە هەوڵ بدە.",
          ),
        );
    }
  }

  bool playing = false, busy = false, loaded = false, seeking = false;
  double speed = 1, position = 0;
  String? error;
  final subscriptions = <StreamSubscription>[];
  String t(String a, String b, String c) => chatText(widget.language, a, b, c);
  String clock(double seconds) =>
      '${seconds.toInt() ~/ 60}:${(seconds.toInt() % 60).toString().padLeft(2, '0')}';
  @override
  void initState() {
    super.initState();
    waveLoad = loadWave();
    subscriptions.add(
      player.onPlayerStateChanged.listen((state) {
        if (mounted) setState(() => playing = state == PlayerState.playing);
      }),
    );
    subscriptions.add(
      player.onPositionChanged.listen((p) {
        if (mounted && !seeking)
          setState(() => position = p.inMilliseconds / 1000);
      }),
    );
    subscriptions.add(
      player.onPlayerComplete.listen((_) {
        if (mounted)
          setState(() {
            playing = false;
            position = 0;
          });
      }),
    );
  }

  @override
  void dispose() {
    for (final s in subscriptions) {
      s.cancel();
    }
    if (VoiceAudioFocus.active == player) VoiceAudioFocus.active = null;
    player.dispose();
    super.dispose();
  }

  Future<void> act(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      if (mounted) setState(() => error = null);
    } catch (_) {
      loaded = false;
      if (mounted)
        setState(
          () => error = t(
            'Cannot play. Retry.',
            'تعذر التشغيل. حاول مجدداً.',
            'ناتوانرێت لێبدرێت. دووبارە.',
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> prepare() async {
    if (loaded) return;
    final url = await widget.client.storage
        .from('chat-voice')
        .createSignedUrl(widget.path, 300)
        .timeout(const Duration(seconds: 20));
    await player.setReleaseMode(ReleaseMode.stop);
    await player.setSource(UrlSource(url, mimeType: 'audio/wav'));
    await player.setPlaybackRate(speed);
    loaded = true;
  }

  Future<void> toggle() => act(() async {
    if (playing) {
      await player.pause();
    } else {
      await prepare();
      if (waveform == null) unawaited(loadWave());
      await player.seek(Duration(milliseconds: (position * 1000).round()));
      await VoiceAudioFocus.claim(player);
      if (VoiceAudioFocus.active == player) await player.resume();
    }
  });
  @override
  Widget build(BuildContext context) {
    final duration = widget.seconds.toDouble().clamp(0.1, 120.0);
    final colors = Theme.of(context).colorScheme;
    final cyan = colors.primary;
    final muted = widget.mine
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    return Container(
      width: 380,
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.fromLTRB(8, 10, 12, 8),
      decoration: BoxDecoration(
        color: widget.mine
            ? colors.primaryContainer
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(widget.mine ? 22 : 4),
          topRight: const Radius.circular(22),
          bottomLeft: const Radius.circular(22),
          bottomRight: const Radius.circular(22),
        ),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (widget.mine)
                  SizedBox(
                    width: 42,
                    height: 46,
                    child: Stack(
                      children: [
                        ClipOval(
                          child: SizedBox(
                            width: 38,
                            height: 38,
                            child: widget.avatarUrl != null
                                ? Image.network(
                                    widget.avatarUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        Icon(Icons.person, color: muted),
                                  )
                                : ColoredBox(
                                    color: colors.surfaceContainerHighest,
                                    child: Icon(Icons.person, color: muted),
                                  ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Icon(Icons.mic, color: cyan, size: 20),
                        ),
                      ],
                    ),
                  ),
                IconButton(
                  tooltip: t(
                    'Play / pause voice',
                    'تشغيل / إيقاف الصوت',
                    'لێدان / ڕاگرتنی دەنگ',
                  ),
                  onPressed: busy ? null : toggle,
                  icon: busy
                      ? SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: cyan,
                          ),
                        )
                      : Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 38,
                          color: muted,
                        ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => Semantics(
                      label: t(
                        'Voice progress',
                        'تقدم الصوت',
                        'پێشکەوتنی دەنگ',
                      ),
                      value: clock(position),
                      increasedValue: clock((position + 5).clamp(0, duration)),
                      decreasedValue: clock((position - 5).clamp(0, duration)),
                      slider: true,
                      onIncrease: () =>
                          seekTo((position + 5).clamp(0, duration)),
                      onDecrease: () =>
                          seekTo((position - 5).clamp(0, duration)),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: busy
                            ? null
                            : (d) => seekTo(
                                (d.localPosition.dx / box.maxWidth).clamp(
                                      0,
                                      1,
                                    ) *
                                    duration,
                              ),
                        onHorizontalDragStart: busy
                            ? null
                            : (_) => seeking = true,
                        onHorizontalDragUpdate: busy
                            ? null
                            : (d) => setState(
                                () => position =
                                    (d.localPosition.dx / box.maxWidth).clamp(
                                      0,
                                      1,
                                    ) *
                                    duration,
                              ),
                        onHorizontalDragEnd: busy
                            ? null
                            : (_) => seekTo(position),
                        onHorizontalDragCancel: () => seeking = false,
                        child: SizedBox(
                          height: 44,
                          child: CustomPaint(
                            painter: VoiceWavePainter(
                              waveform,
                              position / duration,
                              cyan,
                              muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 52,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: colors.onSecondaryContainer,
                      backgroundColor: colors.secondaryContainer,
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: busy
                        ? null
                        : () => act(() async {
                            final next = speed == 1
                                ? 1.5
                                : speed == 1.5
                                ? 2.0
                                : 1.0;
                            if (loaded) await player.setPlaybackRate(next);
                            if (mounted) setState(() => speed = next);
                          }),
                    child: Text(
                      '${speed == 1
                          ? '1'
                          : speed == 2
                          ? '2'
                          : '1.5'}×',
                    ),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                SizedBox(width: widget.mine ? 90 : 48),
                Expanded(
                  child: Text(
                    clock(position > 0 ? position : duration),
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                ),
                Text(
                  TimeOfDay.fromDateTime(
                    DateTime.parse(widget.timestamp).toLocal(),
                  ).format(context),
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                if (widget.mine)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(
                      widget.read ? Icons.done_all : Icons.done,
                      color: widget.read ? cyan : muted,
                      size: 18,
                    ),
                  ),
              ],
            ),
            if (error != null) Text(error!, style: TextStyle(color: muted)),
          ],
        ),
      ),
    );
  }

  Future<void> seekTo(double value) => act(() async {
    try {
      await prepare();
      await player.seek(Duration(milliseconds: (value * 1000).round()));
      if (mounted) setState(() => position = value);
    } finally {
      seeking = false;
    }
  });
}

class VoiceAudioFocus {
  static AudioPlayer? active;
  static Future<void> claim(AudioPlayer next) async {
    final old = active;
    active = next;
    if (old != null && old != next) await old.pause();
  }
}

/// Decode the PCM16 WAV format recorded by this app, using real sample peaks.
List<double> decodeVoicePeaks(Uint8List bytes) => wavPeaks(bytes);

List<double> wavPeaks(Uint8List bytes, {int count = 48}) {
  if (bytes.length < 44) throw const FormatException('Invalid WAV');
  final d = ByteData.sublistView(bytes);
  if (String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF' ||
      d.getUint16(20, Endian.little) != 1 ||
      d.getUint16(34, Endian.little) != 16)
    throw const FormatException('Unsupported WAV');
  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final size = d.getUint32(offset + 4, Endian.little);
    if (String.fromCharCodes(bytes.sublist(offset, offset + 4)) == 'data') {
      final length = math.min(size, bytes.length - offset - 8) ~/ 2;
      return List.generate(count, (i) {
        var peak = 0;
        final end = ((i + 1) * length / count).floor();
        for (var n = (i * length / count).floor(); n < end; n++) {
          peak = math.max(
            peak,
            d.getInt16(offset + 8 + n * 2, Endian.little).abs(),
          );
        }
        return peak / 32768;
      });
    }
    offset += 8 + size + (size % 2);
  }
  throw const FormatException('Missing audio');
}

class VoiceWavePainter extends CustomPainter {
  VoiceWavePainter(this.peaks, this.progress, this.played, this.unplayed);
  final List<double>? peaks;
  final double progress;
  final Color played, unplayed;
  @override
  void paint(Canvas canvas, Size size) {
    final samples = peaks;
    if (samples == null) {
      canvas.drawLine(
        Offset(0, size.height / 2),
        Offset(size.width, size.height / 2),
        Paint()
          ..color = unplayed.withValues(alpha: 0.35)
          ..strokeWidth = 2,
      );
      return;
    }
    final step = size.width / samples.length;
    for (var i = 0; i < samples.length; i++) {
      final h = 3 + math.sqrt(samples[i]) * 33;
      final x = (i + 0.5) * step;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, size.height / 2),
            width: math.min(3, step * 0.55),
            height: h,
          ),
          const Radius.circular(2),
        ),
        Paint()
          ..color = i / samples.length <= progress
              ? played
              : unplayed.withValues(alpha: 0.4),
      );
    }
    canvas.drawCircle(
      Offset(
        (progress * size.width).clamp(5, math.max(5, size.width - 5)),
        size.height / 2,
      ),
      5,
      Paint()..color = played,
    );
  }

  @override
  bool shouldRepaint(covariant VoiceWavePainter old) =>
      old.peaks != peaks ||
      old.progress != progress ||
      old.played != played ||
      old.unplayed != unplayed;
}
