import 'package:go_router/go_router.dart';
import 'package:ziba_chat/ziba_chat.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/store.dart';
import '../core/strings.dart';
import 'buyer_auth.dart';

class BuyerQuestionLink extends ConsumerWidget {
  final String target, language;
  final bool order, platform, iconOnly;
  const BuyerQuestionLink({
    super.key,
    required this.target,
    required this.language,
    this.order = false,
    this.platform = false,
    this.iconOnly = false,
  });
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(demoModeProvider)) return const SizedBox.shrink();
    final label = tr(
      language,
      order
          ? 'helpOrder'
          : platform
          ? 'askPlatform'
          : 'askSeller',
    );
    void openConversation() {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => Consumer(
            builder: (context, ref, _) {
              ref.watch(sessionProvider);
              final user = db.auth.currentUser;
              if (user == null) return const BuyerAuthScreen();
              if (!order && !platform) {
                return ProductChat(
                  client: db,
                  language: language,
                  onOpenProduct: (id) => context.push('/product/$id'),
                  productId: target,
                  title: label,
                );
              }
              return _Questions(
                key: ValueKey(user.id),
                target: target,
                order: order,
                title: label,
                l: language,
                user: user.id,
              );
            },
          ),
        ),
      );
    }

    return iconOnly
        ? IconButton(
            tooltip: label,
            onPressed: openConversation,
            icon: const Icon(Icons.chat_bubble_outline, size: 25),
          )
        : TextButton.icon(
            icon: const Icon(Icons.chat_bubble_outline),
            label: Text(label),
            onPressed: openConversation,
          );
  }
}

class _Questions extends ConsumerStatefulWidget {
  final String target, title, l, user;
  final bool order;
  const _Questions({
    super.key,
    required this.target,
    required this.order,
    required this.title,
    required this.l,
    required this.user,
  });
  @override
  ConsumerState<_Questions> createState() => _QuestionsState();
}

class _QuestionsState extends ConsumerState<_Questions> {
  final input = TextEditingController();
  String topic = 'delivery';
  bool busy = false, failed = false;
  late Future<List<Json>> history = load();
  Future<List<Json>> load() async {
    final rows = await db
        .from('buyer_questions')
        .select('id,topic,question,answer,answer_image,buyer_read_at')
        .eq('buyer_id', widget.user)
        .eq(widget.order ? 'order_id' : 'product_id', widget.target)
        .order('created_at', ascending: false);
    final ids = [
      for (final r in rows)
        if (r['answer'] != null && r['buyer_read_at'] == null) r['id'],
    ];
    if (mounted &&
        ids.isNotEmpty &&
        ModalRoute.of(context)?.isCurrent == true) {
      await db.rpc<void>('read_buyer_replies', params: {'p_ids': ids});
      if (mounted) ref.invalidate(buyerInboxProvider);
    }
    return rows;
  }

  void refresh() => setState(() {
    history = load();
  });
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (busy || input.text.trim().isEmpty) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await db.rpc<String>(
        'ask_buyer_question',
        params: {
          'p_target': widget.target,
          'p_topic': widget.order ? topic : 'product',
          'p_question': input.text.trim(),
        },
      );
      if (mounted) {
        ref.invalidate(buyerInboxProvider);
        input.clear();
        refresh();
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: MaterialLocalizations.of(
              context,
            ).refreshIndicatorSemanticLabel,
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.order)
            DropdownButtonFormField<String>(
              initialValue: topic,
              decoration: InputDecoration(labelText: tr(l, 'helpTopic')),
              items: [
                for (final t in ['pickup', 'delivery', 'refund', 'other'])
                  DropdownMenuItem(value: t, child: Text(tr(l, 'help_$t'))),
              ],
              onChanged: busy ? null : (v) => setState(() => topic = v!),
            ),
          TextField(
            controller: input,
            enabled: !busy,
            onChanged: (_) => setState(() {}),
            minLines: 2,
            maxLines: 5,
            maxLength: 2000,
            decoration: InputDecoration(labelText: tr(l, 'helpQuestion')),
          ),
          if (failed) Text(tr(l, 'helpSendFailed')),
          FilledButton(
            onPressed: busy || input.text.trim().isEmpty ? null : send,
            child: busy
                ? const CircularProgressIndicator()
                : Text(tr(l, 'helpSend')),
          ),
          FutureBuilder<List<Json>>(
            future: history,
            builder: (context, s) {
              if (s.hasError) {
                return TextButton(
                  onPressed: refresh,
                  child: Text(tr(l, 'retry')),
                );
              }
              if (!s.hasData) return const LinearProgressIndicator();
              return Column(
                children: [
                  for (final row in s.data!)
                    Card(
                      child: ListTile(
                        title: Text(row['question'] as String),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row['answer'] as String? ?? tr(l, 'helpWaiting'),
                            ),
                            if (row['answer_image'] != null)
                              _ReplyPhoto(path: row['answer_image'] as String),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

final buyerInboxProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  final user = ref.watch(sessionProvider).value?.session?.user;
  if (user == null) return [];
  final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  final reads = chatReadEvents.stream.listen((_) => ref.invalidateSelf());
  ref.onDispose(reads.cancel);
  final live = ChatLive(db, ref.invalidateSelf);
  ref.onDispose(live.dispose);
  final legacy = await db.rpc<List<dynamic>>('buyer_inbox');
  final chat = await db.rpc<List<dynamic>>('product_chat_inbox_details');
  final result = <Json>[
    ...legacy.cast<Json>().where(
      (r) =>
          r['is_order'] == true ||
          !chat.any((c) => c['product_id'] == r['target']),
    ),
    ...chat.cast<Json>().map(
      (r) => <String, dynamic>{
        ...r,
        'chat_id': r['id'],
        'recipient': tr(ref.read(localeProvider), 'askSeller'),
      },
    ),
  ];
  final hidden =
      await preferences.getStringList('hidden_help_chats:${user.id}') ?? [];
  result.removeWhere(
    (row) =>
        row['chat_id'] == null &&
        hidden.contains('${row['target']}:${row['latest']}'),
  );
  result.sort(
    (a, b) => b['latest'].toString().compareTo(a['latest'].toString()),
  );
  return result;
});

class BuyerInbox extends ConsumerStatefulWidget {
  const BuyerInbox({super.key});
  @override
  ConsumerState<BuyerInbox> createState() => _BuyerInboxState();
}

class _BuyerInboxState extends ConsumerState<BuyerInbox> {
  String search = "";
  @override
  Widget build(BuildContext context) {
    final l = ref.watch(localeProvider);
    final user = ref.watch(sessionProvider).value?.session?.user;
    if (user == null) return const BuyerAuthScreen();
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(l, 'buyerInbox')),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: chatText(
                  l,
                  'Search stores or products',
                  'ابحث عن متجر أو منتج',
                  'گەڕان بۆ فرۆشگا یان بەرهەم',
                ),
              ),
            ),
          ),
        ),
      ),
      body: ref
          .watch(buyerInboxProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: TextButton(
                onPressed: () => ref.invalidate(buyerInboxProvider),
                child: Text(tr(l, 'retry')),
              ),
            ),
            data: (rows) => RefreshIndicator(
              onRefresh: () => ref.refresh(buyerInboxProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(tr(l, 'noMessages')),
                    ),
                  for (final row in rows.where(
                    (r) =>
                        '${r['display_name']} ${r['store_name']} ${r['product_name']} ${r['subject']} ${r['preview']}'
                            .toLowerCase()
                            .contains(search),
                  ))
                    ConversationTile(
                      client: row['chat_id'] != null ? db : null,
                      onDelete: row['chat_id'] != null
                          ? null
                          : () async {
                              final key = 'hidden_help_chats:${user.id}';
                              final hidden =
                                  await preferences.getStringList(key) ?? [];
                              await preferences.setStringList(
                                key,
                                {
                                  ...hidden,
                                  '${row['target']}:${row['latest']}',
                                }.toList(),
                              );
                              if (mounted) ref.invalidate(buyerInboxProvider);
                            },
                      row: row,
                      language: l,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => row['chat_id'] != null
                              ? ProductChat(
                                  client: db,
                                  language: l,
                                  onOpenProduct: (id) =>
                                      context.push('/product/$id'),
                                  conversationId: row['chat_id'] as String,
                                  title: row['subject'] as String,
                                )
                              : _Questions(
                                  target: row['target'] as String,
                                  order: row['is_order'] as bool,
                                  title: row['subject'] as String,
                                  l: l,
                                  user: user.id,
                                ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
    );
  }
}

class _ReplyPhoto extends StatefulWidget {
  const _ReplyPhoto({required this.path});
  final String path;
  @override
  State<_ReplyPhoto> createState() => _ReplyPhotoState();
}

class _ReplyPhotoState extends State<_ReplyPhoto> {
  late Future<String> url = db.storage
      .from('conversation-photos')
      .createSignedUrl(widget.path, 300);
  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: url,
    builder: (context, s) {
      if (s.hasError) {
        return IconButton(
          tooltip: 'Retry photo',
          onPressed: () => setState(() {
            url = db.storage
                .from('conversation-photos')
                .createSignedUrl(widget.path, 300);
          }),
          icon: const Icon(Icons.refresh),
        );
      }
      if (!s.hasData) return const LinearProgressIndicator();
      return GestureDetector(
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) =>
              Dialog(child: InteractiveViewer(child: Image.network(s.data!))),
        ),
        child: Image.network(
          s.data!,
          height: 180,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
        ),
      );
    },
  );
}
