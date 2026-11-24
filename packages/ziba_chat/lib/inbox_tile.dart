import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'ziba_chat.dart' show chatText;

String inboxProduct(Map<String, dynamic> row, String language) {
  final names = row['product_name'];
  return (names is Map
              ? names[language] ?? names['en'] ?? row['subject']
              : row['subject'])
          ?.toString() ??
      '';
}

class ConversationTile extends StatefulWidget {
  const ConversationTile({
    super.key,
    this.client,
    this.onDelete,
    required this.row,
    required this.language,
    required this.onTap,
  });
  final SupabaseClient? client;
  final Future<void> Function()? onDelete;
  final Map<String, dynamic> row;
  final String language;
  final VoidCallback onTap;
  @override
  State<ConversationTile> createState() => _ConversationTileState();
}

class _ConversationTileState extends State<ConversationTile> {
  bool selected = false, busy = false, hidden = false;
  Future<void> remove() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (widget.onDelete != null) {
        await widget.onDelete!();
      } else {
        await widget.client!.rpc(
          'hide_product_conversation',
          params: {'p_conversation': widget.row['chat_id'] ?? widget.row['id']},
        );
      }
      if (mounted) setState(() => hidden = true);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              chatText(
                widget.language,
                'Could not delete. Try again.',
                'تعذر الحذف. حاول مجدداً.',
                'سڕینەوە سەرکەوتوو نەبوو. دووبارە هەوڵ بدەرەوە.',
              ),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (hidden) return const SizedBox.shrink();
    final row = widget.row, language = widget.language;

    final count = (row['unread'] as num?)?.toInt() ?? 0;
    final duration = (row['voice_seconds'] as num?)?.ceil();
    final preview = duration != null
        ? '${chatText(language, 'Voice message', 'رسالة صوتية', 'نامەی دەنگی')} · ${duration ~/ 60}:${(duration % 60).toString().padLeft(2, '0')}'
        : (row['preview']?.toString().isNotEmpty == true
              ? row['preview'].toString()
              : chatText(language, 'Photo', 'صورة', 'وێنە'));
    final date = DateTime.tryParse(row['latest']?.toString() ?? '')?.toLocal();
    final now = DateTime.now();
    final time = date == null
        ? ''
        : DateUtils.isSameDay(date, now)
        ? TimeOfDay.fromDateTime(date).format(context)
        : MaterialLocalizations.of(context).formatShortDate(date);
    final avatar = row['avatar_url']?.toString() ?? '';
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: ClipOval(
        child: SizedBox(
          width: 48,
          height: 48,
          child: avatar.startsWith('https://')
              ? Image.network(
                  avatar,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.storefront_outlined),
                )
              : ColoredBox(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(
                    Icons.person_outline,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
        ),
      ),
      title: Text(
        (row['display_name'] ??
                row['recipient'] ??
                row['store_name'] ??
                row['subject'] ??
                '')
            .toString(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: count > 0 ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            inboxProduct(row, language),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
          Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
      onLongPress: widget.client == null && widget.onDelete == null
          ? null
          : () => setState(() => selected = !selected),
      trailing: selected
          ? IconButton(
              tooltip: chatText(
                language,
                'Delete conversation',
                'حذف المحادثة',
                'سڕینەوەی گفتوگۆ',
              ),
              onPressed: busy ? null : remove,
              icon: busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      Icons.delete_outline,
                      color: Theme.of(context).colorScheme.error,
                    ),
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(time, style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 5),
                if (count > 0)
                  Badge(label: Text(count > 99 ? '99+' : '$count')),
              ],
            ),
      onTap: selected ? () => setState(() => selected = false) : widget.onTap,
    );
  }
}
