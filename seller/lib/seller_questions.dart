import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ziba_chat/ziba_chat.dart';

import 'seller_auth.dart';
import 'seller_language.dart';

String messageText(BuildContext c, String en, String ar, String ku) =>
    chatText(SellerLanguage.of(c).code, en, ar, ku);

class SellerQuestions extends StatefulWidget {
  const SellerQuestions({super.key, this.questionId});
  final String? questionId;
  @override
  State<SellerQuestions> createState() => _InboxState();
}

class _InboxState extends State<SellerQuestions> {
  late Future<List<Json>> future = load();
  Timer? timer;
  ChatLive? live;
  String search = '';
  bool unreadOnly = false;
  Future<List<Json>> load() async =>
      (await db
              .rpc<List<dynamic>>('product_chat_inbox_details')
              .timeout(const Duration(seconds: 20)))
          .cast<Json>();
  @override
  void initState() {
    super.initState();
    live = ChatLive(db, () {
      if (mounted) refresh();
    }, seller: true);
    timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) refresh();
    });
    if (widget.questionId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) open(widget.questionId!);
      });
    }
  }

  @override
  void dispose() {
    live?.dispose();
    timer?.cancel();
    super.dispose();
  }

  void refresh() {
    setState(() {
      future = load();
    });
  }

  Future<void> open(String id, [String? title]) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ProductChat(
          client: db,
          language: SellerLanguage.of(context).code,
          conversationId: id,
          title: title,
        ),
      ),
    );
    if (mounted) refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(messageText(context, 'Messages', 'الرسائل', 'نامەکان')),
      actions: [
        IconButton(
          tooltip: messageText(context, 'Refresh', 'تحديث', 'نوێکردنەوە'),
          onPressed: refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            onChanged: (v) => setState(() => search = v.toLowerCase()),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: messageText(
                context,
                'Search conversations',
                'البحث في المحادثات',
                'گەڕان لە گفتوگۆکان',
              ),
            ),
          ),
        ),
        SwitchListTile(
          title: Text(
            messageText(
              context,
              'Unread only',
              'غير المقروءة فقط',
              'تەنها نەخوێندراوەکان',
            ),
          ),
          value: unreadOnly,
          onChanged: (v) => setState(() => unreadOnly = v),
        ),
        Expanded(
          child: FutureBuilder<List<Json>>(
            future: future,
            builder: (c, s) {
              if (s.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: refresh,
                    child: Text(
                      messageText(
                        context,
                        'Could not load messages. Retry',
                        'تعذر تحميل الرسائل. حاول مجدداً',
                        'نامەکان بارنەکران. دووبارە',
                      ),
                    ),
                  ),
                );
              }
              if (!s.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final rows = s.data!
                  .where(
                    (r) =>
                        (!unreadOnly || (r['unread'] as num) > 0) &&
                        '${r['display_name']} ${r['store_name']} ${r['product_name']} ${r['subject']} ${r['preview']}'
                            .toLowerCase()
                            .contains(search),
                  )
                  .toList();
              if (rows.isEmpty) {
                return Center(
                  child: Text(
                    messageText(
                      context,
                      'No conversations here',
                      'لا توجد محادثات هنا',
                      'هیچ گفتوگۆیەک نییە',
                    ),
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () async {
                  refresh();
                  await future;
                },
                child: ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (c, i) {
                    final r = rows[i];
                    return ConversationTile(
                      client: db,
                      row: r,
                      language: SellerLanguage.of(context).code,
                      onTap: () =>
                          open(r['id'], r['display_name'] ?? r['subject']),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class SellerMessagesButton extends StatefulWidget {
  const SellerMessagesButton({super.key});
  @override
  State<SellerMessagesButton> createState() => _MessagesButtonState();
}

class _MessagesButtonState extends State<SellerMessagesButton> {
  int unread = 0;
  StreamSubscription<String>? reads;
  Timer? timer;
  ChatLive? live;
  bool loading = false;
  @override
  void initState() {
    super.initState();
    live = ChatLive(db, load, seller: true);
    load();
    reads = chatReadEvents.stream.listen((_) => load());
    timer = Timer.periodic(const Duration(seconds: 30), (_) => load());
  }

  @override
  void dispose() {
    live?.dispose();
    timer?.cancel();
    reads?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    if (loading) return;
    loading = true;
    try {
      final rows = await db
          .rpc<List<dynamic>>('product_chat_inbox_details')
          .timeout(const Duration(seconds: 20));
      if (mounted) {
        setState(
          () => unread = rows.fold<int>(
            0,
            (sum, r) => sum + (r['unread'] as num).toInt(),
          ),
        );
      }
    } catch (_) {
    } finally {
      loading = false;
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: messageText(context, 'Messages', 'الرسائل', 'نامەکان'),
    icon: Badge(
      isLabelVisible: unread > 0,
      label: Text('$unread'),
      child: const Icon(Icons.mail_outline, color: Colors.white),
    ),
    onPressed: () async {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const SellerQuestions()),
      );
      if (mounted) load();
    },
  );
}
