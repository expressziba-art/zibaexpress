import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/store.dart';
import '../core/strings.dart';

class CancelOrderButton extends ConsumerStatefulWidget {
  final String orderId;
  final String language;
  final VoidCallback onCancelled;
  final Future<void> Function()? submitCancellation;
  const CancelOrderButton({
    super.key,
    required this.orderId,
    required this.language,
    required this.onCancelled,
    this.submitCancellation,
  });
  @override
  ConsumerState<CancelOrderButton> createState() => _CancelOrderButtonState();
}

class _CancelOrderButtonState extends ConsumerState<CancelOrderButton> {
  bool busy = false;
  String? error;
  Future<void> cancel() async {
    if (busy) return;
    final l = widget.language;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(l, 'cancelOrder')),
        content: Text(tr(l, 'cancelOrderConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(tr(l, 'keepOrder')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr(l, 'confirmCancelOrder')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (widget.submitCancellation != null) {
        await widget.submitCancellation!();
      } else {
        await db
            .rpc<void>(
              'cancel_customer_order',
              params: {'p_order': widget.orderId},
            )
            .timeout(const Duration(seconds: 25));
      }
      if (!mounted) return;
      ref.invalidate(ordersProvider);
      ref.invalidate(catalogProvider);
      ref.invalidate(favoriteCatalogProvider);
      widget.onCancelled();
    } on PostgrestException catch (e) {
      if (mounted) {
        final processed = e.message.contains('already processed');
        setState(
          () => error = tr(
            l,
            processed ? 'cancelOrderUnavailable' : 'cancelOrderFailed',
          ),
        );
        if (processed) ref.invalidate(ordersProvider);
      }
    } catch (_) {
      if (mounted) setState(() => error = tr(l, 'cancelOrderFailed'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: busy ? null : cancel,
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xffb42318),
          ),
          icon: busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.cancel_outlined, size: 18),
          label: Text(
            tr(widget.language, busy ? 'cancellingOrder' : 'cancelOrder'),
          ),
        ),
        if (error != null)
          Text(
            error!,
            style: const TextStyle(color: Color(0xffb42318)),
            semanticsLabel: error,
          ),
      ],
    ),
  );
}
