import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/store.dart';
import '../core/strings.dart';

class FavoriteButton extends ConsumerStatefulWidget {
  final String productId;
  final String? productName;
  final double iconSize;
  const FavoriteButton({
    super.key,
    required this.productId,
    this.productName,
    this.iconSize = 14,
  });

  @override
  ConsumerState<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends ConsumerState<FavoriteButton> {
  bool saving = false;

  Future<void> toggle() async {
    if (saving) return;
    final messenger = ScaffoldMessenger.of(context);
    final language = ref.read(localeProvider);
    setState(() => saving = true);
    String message;
    try {
      final added = await ref
          .read(favoritesProvider.notifier)
          .toggle(widget.productId);
      if (added == null) return;
      message = added ? 'favoriteAdded' : 'favoriteRemoved';
    } catch (_) {
      message = 'favoriteSaveFailed';
    } finally {
      if (mounted) setState(() => saving = false);
    }
    if (messenger.mounted) {
      messenger
        ..removeCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(tr(language, message)),
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(favoritesProvider).contains(widget.productId);
    final label = tr(
      ref.watch(localeProvider),
      saving ? 'savingChanges' : 'favorites',
    );
    return Semantics(
      toggled: selected,
      child: IconButton(
        tooltip: [
          label,
          if (widget.productName != null) widget.productName!,
        ].join(', '),
        onPressed: saving ? null : toggle,
        style: IconButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: selected
              ? const Color(0xffc32453)
              : const Color(0xff636675),
          minimumSize: const Size(48, 48),
        ),
        icon: Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  selected ? Icons.favorite : Icons.favorite_border,
                  size: widget.iconSize,
                ),
        ),
      ),
    );
  }
}
