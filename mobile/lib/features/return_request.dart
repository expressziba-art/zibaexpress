import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/store.dart';
import '../core/strings.dart';

class ReturnRequestPanel extends ConsumerStatefulWidget {
  final Json order;
  final String language;
  final Future<void> Function(String reason)? submitRequest;
  const ReturnRequestPanel({
    super.key,
    required this.order,
    required this.language,
    this.submitRequest,
  });
  @override
  ConsumerState<ReturnRequestPanel> createState() => _ReturnRequestPanelState();
}

class _ReturnRequestPanelState extends ConsumerState<ReturnRequestPanel> {
  bool busy = false, sent = false;
  String? error;
  Json? submittedRequest;
  Future<void> request() async {
    final reason = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(widget.language, 'requestReturn')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr(widget.language, 'returnInfo')),
              const SizedBox(height: 16),
              TextField(
                controller: reason,
                maxLength: 2000,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: tr(widget.language, 'returnReason'),
                ),
              ),
              Text(tr(widget.language, 'returnManual')),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(tr(widget.language, 'cancelReturn')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, reason.text.trim()),
            child: Text(tr(widget.language, 'submitReturn')),
          ),
        ],
      ),
    );
    // Dispose after the closing dialog has finished its animation.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    reason.dispose();
    if (value == null || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (widget.submitRequest != null) {
        await widget.submitRequest!(value);
      } else {
        submittedRequest = await db
            .rpc<Json>(
              widget.order['package_id'] == null
                  ? 'request_return'
                  : 'request_package_return',
              params: {
                if (widget.order['package_id'] == null)
                  'p_order': widget.order['id']
                else
                  'p_package': widget.order['package_id'],
                'p_reason': value,
              },
            )
            .timeout(const Duration(seconds: 25));
      }
      if (!mounted) return;
      submittedRequest ??= {'status': 'requested', 'reason': value};
      setState(() => sent = true);
      ref.invalidate(ordersProvider);
    } on PostgrestException catch (e) {
      if (mounted) {
        setState(
          () => error = tr(
            widget.language,
            e.message.contains('window expired')
                ? 'returnExpired'
                : e.message.contains('Delivery time unavailable')
                ? 'returnTimeMissing'
                : 'returnFailed',
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => error = tr(widget.language, 'returnFailed'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.language;
    // PostgREST embeds this unique order_id relation as one object, not an array.
    // Accept arrays too for cached data and test fixtures.
    final raw = widget.order['return_requests'];
    final requests = raw is Map
        ? <Map>[raw]
        : raw is List
        ? raw.whereType<Map>().toList()
        : <Map>[];
    if (requests.isNotEmpty || sent) {
      final request = requests.isEmpty
          ? submittedRequest ?? <String, dynamic>{}
          : requests.first;
      final status = request['status'] as String? ?? 'requested';
      final reason = (request['reason'] as String? ?? '').trim();
      final created = DateTime.tryParse(request['created_at'] as String? ?? '');
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(l, 'returnRequest'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                tr(l, 'return_$status'),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              if (created != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    '${tr(l, 'returnRequestedOn')}: ${DateFormat.yMMMd(l == 'ckb' ? 'ar' : l).add_jm().format(created.toLocal())}',
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                tr(l, 'returnReasonLabel'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                reason.isEmpty ? tr(l, 'noReturnReason') : reason,
                style: reason.isEmpty
                    ? null
                    : const TextStyle(color: Color(0xffb42318)),
              ),
              const SizedBox(height: 8),
              if ((request['customer_note'] as String? ?? '')
                  .trim()
                  .isNotEmpty) ...[
                Text(
                  tr(l, 'returnCustomerNote'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  request['customer_note'] as String,
                  style: const TextStyle(color: Color(0xffb42318)),
                ),
              ],
              Text(tr(l, 'returnManual')),
            ],
          ),
        ),
      );
    }
    if (widget.order['status'] != 'delivered') return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr(l, 'returnInfo')),
            const SizedBox(height: 12),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            OutlinedButton.icon(
              onPressed: busy ? null : request,
              icon: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.assignment_return_outlined),
              label: Text(tr(l, 'requestReturn')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Return decisions remain visible even while the order details are collapsed.
class ReturnUpdateSummary extends StatelessWidget {
  final Json order;
  final String language;
  const ReturnUpdateSummary({
    super.key,
    required this.order,
    required this.language,
  });
  @override
  Widget build(BuildContext context) {
    final raw = order['return_requests'];
    final request = raw is Map
        ? raw
        : raw is List && raw.isNotEmpty && raw.first is Map
        ? raw.first as Map
        : null;
    if (request == null) return const SizedBox.shrink();
    final status = request['status'] as String? ?? 'requested';
    final note = (request['customer_note'] as String? ?? '').trim();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(language, 'return_$status'),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: status == 'rejected'
                  ? const Color(0xffb42318)
                  : Theme.of(context).colorScheme.primary,
            ),
          ),
          if (note.isNotEmpty)
            Text(
              '${tr(language, 'returnCustomerNote')}: $note',
              style: const TextStyle(fontSize: 12, color: Color(0xffb42318)),
              softWrap: true,
            ),
        ],
      ),
    );
  }
}
