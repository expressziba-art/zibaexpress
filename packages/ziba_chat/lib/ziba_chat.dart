export 'inbox_tile.dart';
import 'dart:async';
import 'chat_live.dart';
export 'chat_live.dart';
import 'dart:convert';
import 'chat_drafts.dart';
import 'message_input.dart';

import 'voice_message.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

final chatReadEvents = StreamController<String>.broadcast();

typedef ChatRow = Map<String, dynamic>;
String chatText(String l, String en, String ar, String ku) => l == 'ar'
    ? ar
    : l == 'ckb'
    ? ku
    : en;

/// A single send operation retains its ID and payload until acknowledged.
class PendingChatMessage {
  PendingChatMessage(this.body, this.bytes, this.extension, {String? operation})
    : id = operation ?? const Uuid().v4();
  final String id, body;
  final Uint8List? bytes;
  final String? extension;
  bool uploaded = false;
}

class ProductChat extends StatefulWidget {
  const ProductChat({
    super.key,
    required this.client,
    required this.language,
    this.onOpenProduct,
    this.productId,
    this.conversationId,
    this.title,
  });
  final ValueChanged<String>? onOpenProduct;
  final SupabaseClient client;
  final String language;
  final String? productId, conversationId, title;
  @override
  State<ProductChat> createState() => _ProductChatState();
}

class _ProductChatState extends State<ProductChat> {
  final input = TextEditingController(), scroll = ScrollController();
  String? id;
  String? loadError;
  ChatRow? snapshot;
  ChatDraftStore? drafts;
  bool draftReady = false, restoring = false;
  String? draftError;
  Future<void> restoreDraft() async {
    if (draftReady) return;
    drafts ??= ChatDraftStore(
      'zibaexpress',
      widget.client.auth.currentUser?.id ?? 'guest',
      id!,
    );
    final data = await drafts!.read();
    if (!mounted) return;
    restoring = true;
    if (data != null) {
      input.text = data['text'] as String? ?? '';
      photo = data['photo'] == null ? null : base64Decode(data['photo']);
      extension = data['extension'];
      if (data['operation'] != null) {
        pending = PendingChatMessage(
          input.text,
          photo,
          extension,
          operation: data['operation'],
        );
        failed = true;
      }
    }
    restoring = false;
    draftReady = true;
  }

  Future<void> saveDraft() async {
    if (!draftReady || restoring) return;
    final data = input.text.isEmpty && photo == null && pending == null
        ? null
        : <String, dynamic>{
            'text': input.text,
            'photo': photo == null ? null : base64Encode(photo!),
            'extension': extension,
            'operation': pending?.id,
          };
    try {
      await drafts!.write(data);
      if (mounted && draftError != null) setState(() => draftError = null);
    } catch (_) {
      if (mounted)
        setState(
          () => draftError = t(
            'Draft could not be saved on this device.',
            'تعذر حفظ المسودة على هذا الجهاز.',
            'ڕەشنووس لەم ئامێرە پاشەکەوت نەکرا.',
          ),
        );
    }
  }

  List<ChatRow> rows = [];
  Timer? timer;
  ChatLive? live;
  bool reloadQueued = false;
  bool loading = true,
      fetching = false,
      busy = false,
      failed = false,
      loadFailed = false,
      picking = false;
  Uint8List? photo;
  String? extension;
  PendingChatMessage? pending;
  String t(String en, String ar, String ku) =>
      chatText(widget.language, en, ar, ku);
  @override
  void initState() {
    super.initState();
    input.addListener(saveDraft);
    input.addListener(inputChanged);
    load();
    timer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) load();
    });
  }

  @override
  void dispose() {
    live?.dispose();
    timer?.cancel();
    input.removeListener(saveDraft);
    input.removeListener(inputChanged);
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void inputChanged() {
    if (mounted) setState(() {});
  }

  Future<void> attachments() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(t("Photos", "الصور", "وێنەکان")),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: Text(t("Camera", "الكاميرا", "کامێرا")),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source != null && mounted) await pick(source);
  }

  Future<void> load() async {
    if (!mounted) return;
    if (fetching) {
      reloadQueued = true;
      return;
    }
    fetching = true;
    try {
      if (id == null && widget.productId != null) {
        final product = await widget.client
            .from('products')
            .select('seller_id')
            .eq('id', widget.productId!)
            .maybeSingle()
            .timeout(const Duration(seconds: 20));
        if (product != null &&
            product['seller_id'] != null &&
            product['seller_id'] == widget.client.auth.currentUser?.id) {
          throw StateError('own_store');
        }
      }
      id ??= await widget.client
          .rpc<String>(
            'open_product_conversation',
            params: {
              'p_product': widget.productId,
              'p_conversation': widget.conversationId,
            },
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      live ??= ChatLive(widget.client, () {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) load();
      }, conversation: id);
      if (snapshot == null) {
        final conversation = await widget.client
            .from('product_conversations')
            .select('product_snapshot')
            .eq('id', id!)
            .maybeSingle()
            .timeout(const Duration(seconds: 20));
        snapshot = Map<String, dynamic>.from(
          conversation?['product_snapshot'] ?? {},
        );
      }
      await restoreDraft();
      // Paginate without losing older history; newest appears nearest the composer.
      final result = <ChatRow>[];
      for (var offset = 0; ; offset += 200) {
        final page = await widget.client
            .from('product_messages')
            .select()
            .eq('conversation_id', id!)
            .order('created_at', ascending: false)
            .order('id')
            .range(offset, offset + 199)
            .timeout(const Duration(seconds: 20));
        result.addAll(page);
        if (page.length < 200) break;
      }
      if (!mounted) return;
      setState(() {
        rows = result;
        loading = false;
        loadFailed = false;
      });
      final unseen = result
          .where(
            (r) =>
                r['sender_id'] != widget.client.auth.currentUser?.id &&
                r['read_at'] == null,
          )
          .map((r) => r['id'])
          .toList();
      if (unseen.isNotEmpty && ModalRoute.of(context)?.isCurrent == true) {
        await widget.client
            .rpc('read_product_messages', params: {'p_ids': unseen})
            .timeout(const Duration(seconds: 20));
        chatReadEvents.add(id!);
      }
    } catch (error) {
      if (mounted)
        setState(() {
          loadError = error is StateError && error.message == 'own_store'
              ? t(
                  'You are signed in as this store’s owner. Use a different buyer account to message this seller.',
                  'أنت مسجل الدخول بحساب مالك هذا المتجر. استخدم حساب مشتري آخر لمراسلة البائع.',
                  'بە هەژماری خاوەنی ئەم فرۆشگایە چوویتە ژوورەوە. هەژمارێکی تری کڕیار بەکاربهێنە بۆ ناردنی نامە.',
                )
              : error is PostgrestException
              ? t(
                      'Chat could not open',
                      'تعذر فتح المحادثة',
                      'گفتوگۆ نەکرایەوە',
                    ) +
                    ' (${error.code ?? 'server'}): ${error.message}'
              : t(
                  'Connection interrupted. Your draft is safe here.',
                  'انقطع الاتصال. مسودتك محفوظة هنا.',
                  'پەیوەندی پچڕا. ڕەشنووسەکەت لێرە پارێزراوە.',
                );
          loadFailed = true;
          loading = false;
        });
    } finally {
      fetching = false;
      if (reloadQueued && mounted) {
        reloadQueued = false;
        scheduleMicrotask(load);
      }
    }
  }

  void notice(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> pick([ImageSource source = ImageSource.gallery]) async {
    if (picking || busy || pending != null) return;
    setState(() => picking = true);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      String? ext;
      if (bytes.length > 3 && bytes[0] == 255 && bytes[1] == 216) ext = 'jpg';
      if (bytes.length > 8 &&
          bytes[0] == 137 &&
          bytes[1] == 80 &&
          bytes[2] == 78 &&
          bytes[3] == 71)
        ext = 'png';
      if (bytes.length > 12 &&
          String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
          String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP')
        ext = 'webp';
      if (ext == null || bytes.length > 5242880) {
        notice(
          t(
            'Choose a JPG, PNG or WebP photo under 5 MB.',
            'اختر صورة JPG أو PNG أو WebP أقل من 5 ميغابايت.',
            'وێنەی JPG، PNG یان WebP کەمتر لە ٥ مێگابایت هەڵبژێرە.',
          ),
        );
        return;
      }
      if (mounted)
        setState(() {
          photo = bytes;
          extension = ext;
        });
      await saveDraft();
    } catch (_) {
      notice(
        t(
          'Could not open photo. Try again.',
          'تعذر فتح الصورة. حاول مجدداً.',
          'وێنە نەکرایەوە. دووبارە هەوڵ بدە.',
        ),
      );
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  Future<void> send() async {
    if (busy ||
        id == null ||
        (pending == null && input.text.trim().isEmpty && photo == null))
      return;
    pending ??= PendingChatMessage(input.text.trim(), photo, extension);
    final message = pending!;
    setState(() {
      busy = true;
      failed = false;
    });
    final path = message.bytes == null
        ? null
        : '$id/${widget.client.auth.currentUser!.id}/${message.id}.${message.extension}';
    try {
      await saveDraft();
      if (path != null && !message.uploaded) {
        try {
          await widget.client.storage
              .from('chat-photos')
              .uploadBinary(
                path,
                message.bytes!,
                fileOptions: FileOptions(
                  contentType:
                      'image/${message.extension == 'jpg' ? 'jpeg' : message.extension}',
                ),
              )
              .timeout(const Duration(seconds: 30));
        } catch (_) {
          // A lost upload response is successful only if the stored bytes match.
          final stored = await widget.client.storage
              .from('chat-photos')
              .download(path)
              .timeout(const Duration(seconds: 20));
          if (stored.length != message.bytes!.length) rethrow;
          for (var i = 0; i < stored.length; i++) {
            if (stored[i] != message.bytes![i]) rethrow;
          }
        }
        message.uploaded = true;
      }
      await widget.client
          .rpc(
            'send_product_message',
            params: {
              'p_conversation': id,
              'p_client': message.id,
              'p_body': message.body,
              'p_image': path,
            },
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      setState(() {
        input.clear();
        photo = null;
        extension = null;
        pending = null;
      });
      await saveDraft();
      await load();
      if (scroll.hasClients) scroll.jumpTo(0);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget productPreview() {
    final data = snapshot!;
    final product = (data['product_id'] as String?) ?? widget.productId;
    final names = data['name'];
    final name = names is Map
        ? (names[widget.language] ??
              names['en'] ??
              names.values.firstOrNull ??
              '')
        : names ?? '';
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: product == null || widget.onOpenProduct == null
            ? null
            : () => widget.onOpenProduct!(product),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child:
                      data['image_url'] is String &&
                          (data['image_url'] as String).isNotEmpty
                      ? Image.network(
                          data['image_url'],
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.image_outlined),
                        )
                      : const Icon(Icons.inventory_2_outlined),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t(
                        'Product discussed',
                        'المنتج موضوع المحادثة',
                        'بەرهەمی گفتوگۆ',
                      ),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    Text(
                      name.toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (data['price'] != null) Text('${data['price']} IQD'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> report(ChatRow row) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(
          t('Report message', 'الإبلاغ عن رسالة', 'ڕاپۆرتکردنی نامە'),
        ),
        children: [
          for (final item in [
            [
              'Abuse or harassment',
              'إساءة أو مضايقة',
              'سووکایەتی یان بێزارکردن',
            ],
            ['Spam or scam', 'رسائل مزعجة أو احتيال', 'نامەی بێزارکەر یان فێڵ'],
            ['Inappropriate content', 'محتوى غير لائق', 'ناوەڕۆکی نەگونجاو'],
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, item.first),
              child: Text(t(item[0], item[1], item[2])),
            ),
        ],
      ),
    );
    if (reason == null) return;
    try {
      await widget.client
          .rpc(
            'report_product_message',
            params: {'p_message': row['id'], 'p_reason': reason},
          )
          .timeout(const Duration(seconds: 20));
      notice(
        t(
          'Report sent to ZibaExpress.',
          'تم إرسال البلاغ إلى ZibaExpress.',
          'ڕاپۆرتەکە بۆ ZibaExpress نێردرا.',
        ),
      );
    } catch (_) {
      notice(
        t(
          'Report failed. Please retry.',
          'تعذر الإبلاغ. حاول مجدداً.',
          'ڕاپۆرت نەنێردرا. دووبارە هەوڵ بدە.',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title ?? t('Conversation', 'المحادثة', 'گفتوگۆ')),
      actions: [
        IconButton(
          tooltip: t('Refresh', 'تحديث', 'نوێکردنەوە'),
          onPressed: load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          if (snapshot != null && snapshot!.isNotEmpty) productPreview(),
          if (loadFailed)
            MaterialBanner(
              forceActionsBelow: true,
              content: Text(
                loadError ??
                    t(
                      'Connection interrupted. Your draft is safe here.',
                      'انقطع الاتصال. مسودتك محفوظة هنا.',
                      'پەیوەندی پچڕا. ڕەشنووسەکەت لێرە پارێزراوە.',
                    ),
              ),
              actions: [
                TextButton(
                  onPressed: load,
                  child: Text(t('Retry', 'إعادة المحاولة', 'دووبارە')),
                ),
              ],
            ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                ? Center(
                    child: Text(
                      t(
                        'Start a conversation about this product.',
                        'ابدأ محادثة حول هذا المنتج.',
                        'گفتوگۆیەک دەربارەی ئەم بەرهەمە دەست پێ بکە.',
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: scroll,
                    reverse: true,
                    padding: const EdgeInsets.all(12),
                    itemCount: rows.length,
                    itemBuilder: (context, index) {
                      final row = rows[index],
                          mine =
                              row['sender_id'] ==
                              widget.client.auth.currentUser?.id;
                      final colors = Theme.of(context).colorScheme;
                      if (row['voice_path'] != null)
                        return Align(
                          alignment: mine
                              ? AlignmentDirectional.centerEnd
                              : AlignmentDirectional.centerStart,
                          child: GestureDetector(
                            onLongPress: mine ? null : () => report(row),
                            child: VoiceMessageBubble(
                              key: ValueKey(row['id']),
                              client: widget.client,
                              path: row['voice_path'],
                              seconds: row['voice_seconds'] ?? 0,
                              language: widget.language,
                              mine: mine,
                              timestamp: row['created_at'],
                              read: row['read_at'] != null,
                            ),
                          ),
                        );

                      return Align(
                        alignment: mine
                            ? AlignmentDirectional.centerEnd
                            : AlignmentDirectional.centerStart,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: GestureDetector(
                            onLongPress: mine ? null : () => report(row),
                            onSecondaryTap: mine ? null : () => report(row),
                            child: Card(
                              color: mine
                                  ? colors.primaryContainer
                                  : colors.surfaceContainerHighest,
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (row['image'] != null)
                                      ChatPhoto(
                                        key: ValueKey(row['image']),
                                        client: widget.client,
                                        path: row['image'],
                                        legacy: row['client_id'] == row['id']
                                            ? false
                                            : !row['image']
                                                  .toString()
                                                  .startsWith('$id/'),
                                      ),
                                    if (row['voice_path'] == null &&
                                        (row['body'] as String).isNotEmpty)
                                      SelectableText(
                                        row['body'],
                                        style: TextStyle(
                                          color: mine
                                              ? colors.onPrimaryContainer
                                              : colors.onSurface,
                                        ),
                                      ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          TimeOfDay.fromDateTime(
                                            DateTime.parse(
                                              row['created_at'],
                                            ).toLocal(),
                                          ).format(context),
                                          style: Theme.of(
                                            context,
                                          ).textTheme.labelSmall,
                                        ),
                                        if (mine) ...[
                                          const SizedBox(width: 8),
                                          Icon(
                                            row['read_at'] == null
                                                ? Icons.done
                                                : Icons.done_all,
                                            size: 16,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            row['read_at'] == null
                                                ? t('Sent', 'أرسلت', 'نێردرا')
                                                : t(
                                                    'Read',
                                                    'مقروءة',
                                                    'خوێندراوەتەوە',
                                                  ),
                                            style: Theme.of(
                                              context,
                                            ).textTheme.labelSmall,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (draftError != null)
            Padding(padding: const EdgeInsets.all(8), child: Text(draftError!)),
          if (photo != null)
            SizedBox(
              height: 76,
              child: Row(
                children: [
                  Image.memory(
                    photo!,
                    width: 76,
                    height: 76,
                    fit: BoxFit.cover,
                  ),
                  IconButton(
                    tooltip: t('Remove photo', 'حذف الصورة', 'سڕینەوەی وێنە'),
                    onPressed: busy || pending != null
                        ? null
                        : () {
                            setState(() => photo = null);
                            saveDraft();
                          },
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          if (failed)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                t(
                  'Not confirmed. Tap retry to send this same message safely.',
                  'لم يتم التأكيد. اضغط إعادة المحاولة لإرسال نفس الرسالة بأمان.',
                  'پشتڕاست نەکرایەوە. دووبارە هەوڵ بدە بۆ ناردنی هەمان نامە بە سەلامەتی.',
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: id == null
                ? const SizedBox.shrink()
                : VoiceComposer(
                    key: ValueKey(id),
                    client: widget.client,
                    conversation: id!,
                    language: widget.language,
                    enabled: !busy && !picking && pending == null && draftReady,
                    onSent: load,
                    hasMessage:
                        input.text.trim().isNotEmpty ||
                        photo != null ||
                        pending != null,
                    sendingText: busy,
                    sendLabel: failed
                        ? t("Retry", "إعادة المحاولة", "دووبارە")
                        : t("Send", "إرسال", "ناردن"),
                    onSendText: send,
                    textComposer: MessageInput(
                      controller: input,
                      enabled:
                          !busy && !picking && pending == null && draftReady,
                      hint: t('Message', 'رسالة', 'نامە'),
                      onAttach: attachments,
                      onCamera: () => pick(ImageSource.camera),
                    ),
                  ),
          ),
        ],
      ),
    ),
  );
}

class ChatPhoto extends StatefulWidget {
  const ChatPhoto({
    super.key,
    required this.client,
    required this.path,
    this.legacy = false,
  });
  final SupabaseClient client;
  final String path;
  final bool legacy;
  @override
  State<ChatPhoto> createState() => _ChatPhotoState();
}

class _ChatPhotoState extends State<ChatPhoto> {
  late Future<String> url = sign();
  Future<String> sign() => widget.client.storage
      .from(widget.legacy ? 'conversation-photos' : 'chat-photos')
      .createSignedUrl(widget.path, 300);
  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: url,
    builder: (c, s) {
      if (s.hasError)
        return IconButton(
          tooltip: 'Retry photo',
          onPressed: () => setState(() {
            url = sign();
          }),
          icon: const Icon(Icons.refresh),
        );
      if (!s.hasData) return const LinearProgressIndicator();
      return InkWell(
        onTap: () => showDialog(
          context: context,
          builder: (_) => Dialog(
            child: InteractiveViewer(
              maxScale: 5,
              child: Image.network(s.data!),
            ),
          ),
        ),
        child: Image.network(
          s.data!,
          height: 180,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => IconButton(
            tooltip: 'Retry photo',
            onPressed: () => setState(() {
              url = sign();
            }),
            icon: const Icon(Icons.refresh),
          ),
        ),
      );
    },
  );
}
