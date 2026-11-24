import 'package:flutter/material.dart';

/// The message pill is independent of transport and recording state.
class MessageInput extends StatelessWidget {
  const MessageInput({
    super.key,
    required this.controller,
    required this.enabled,
    required this.hint,
    required this.onAttach,
    required this.onCamera,
  });
  final TextEditingController controller;
  final bool enabled;
  final String hint;
  final VoidCallback onAttach, onCamera;

  Future<void> emojis(BuildContext context) async {
    final emoji = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      builder: (c) => SafeArea(
        child: SizedBox(
          height: 260,
          child: GridView.count(
            crossAxisCount: 7,
            padding: const EdgeInsets.all(12),
            children: [
              for (final e in [
                '😀',
                '😃',
                '😊',
                '😍',
                '🥰',
                '😂',
                '😅',
                '😎',
                '🤔',
                '😢',
                '😭',
                '😮',
                '👍',
                '👎',
                '🙏',
                '👏',
                '🙌',
                '❤️',
                '💜',
                '🔥',
                '✨',
                '🎉',
                '✅',
                '❌',
                '📦',
                '🛒',
                '💬',
                '👋',
              ])
                Semantics(
                  label: e,
                  button: true,
                  child: InkWell(
                    onTap: () => Navigator.pop(c, e),
                    child: Center(
                      child: Text(e, style: const TextStyle(fontSize: 28)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (emoji == null) return;
    final selection = controller.selection;
    final start = selection.isValid ? selection.start : controller.text.length;
    final end = selection.isValid ? selection.end : start;
    if (controller.text.length - (end - start) + emoji.length > 2000) return;
    controller.value = TextEditingValue(
      text: controller.text.replaceRange(start, end, emoji),
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 56),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(30),
    ),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Emoji',
            onPressed: enabled ? () => emojis(context) : null,
            icon: const Icon(Icons.sticky_note_2_outlined),
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            iconSize: 25,
          ),
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              minLines: 1,
              maxLines: 4,
              maxLength: 2000,
              textDirection: Directionality.of(context),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 18,
                height: 1.3,
              ),
              cursorColor: Theme.of(context).colorScheme.primary,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 18,
                  fontWeight: FontWeight.w400,
                ),
                counterText: '',
                isDense: true,
                filled: false,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Attachments',
            onPressed: enabled ? onAttach : null,
            icon: const Icon(Icons.attach_file),
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            iconSize: 25,
          ),
          IconButton(
            tooltip: 'Camera',
            onPressed: enabled ? onCamera : null,
            icon: const Icon(Icons.camera_alt_outlined),
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            iconSize: 25,
          ),
        ],
      ),
    ),
  );
}
