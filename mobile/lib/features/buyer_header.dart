import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/brand.dart';
import '../core/appearance.dart';
import '../core/store.dart';
import '../core/strings.dart';
import 'notifications.dart';
import 'buyer_questions.dart';

class BuyerHeader extends ConsumerWidget {
  const BuyerHeader({super.key, required this.onCart, this.showBack = false});
  final VoidCallback onCart;
  final bool showBack;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(localeProvider);
    final cart = ref.watch(cartProvider);
    final count = cart.values.map((entry) => entry.$1.id).toSet().length;
    return Container(
      height: 48,
      color: AppPalette.of(context).bar,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        textDirection: TextDirection.ltr,
        children: [
          if (showBack) BackButton(color: AppPalette.of(context).onBar),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: TwirlingWordmark(),
              ),
            ),
          ),
          if (!ref.watch(demoModeProvider) &&
              ref.watch(sessionProvider).value?.session != null)
            IconButton(
              tooltip: tr(l, 'buyerInbox'),
              onPressed: () => context.push('/inbox'),
              icon: Badge(
                backgroundColor: const Color(0xffe00020),
                textColor: AppPalette.of(context).onBar,
                label: Text(
                  '${(ref.watch(buyerInboxProvider).value ?? []).fold<int>(0, (sum, r) => sum + (r['unread'] as num).toInt()).clamp(0, 99)}',
                ),
                isLabelVisible: (ref.watch(buyerInboxProvider).value ?? []).any(
                  (r) => (r['unread'] as num) > 0,
                ),
                child: Icon(
                  Icons.mail_outline,
                  color: AppPalette.of(context).onBar,
                  size: 24,
                ),
              ),
            ),
          if (!ref.watch(demoModeProvider) &&
              ref.watch(sessionProvider).asData?.value.session != null)
            IconButton(
              tooltip: tr(l, 'orderUpdates'),
              onPressed: () => context.push('/notifications'),
              style: IconButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.all(12),
              ),
              icon: BuyerNotificationBell(
                unread:
                    (ref.watch(customerNotificationsProvider).value ?? <Json>[])
                        .where((row) => row['read_at'] == null)
                        .length,
              ),
            ),
          IconButton(
            tooltip: tr(l, 'giftsAndOffers'),
            onPressed: () => context.push('/offers'),
            style: IconButton.styleFrom(
              foregroundColor: AppPalette.of(context).onBar,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.all(5),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.redeem_outlined, size: 17),
          ),
          IconButton(
            tooltip: tr(l, 'cart'),
            onPressed: onCart,
            style: IconButton.styleFrom(
              foregroundColor: AppPalette.of(context).onBar,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.all(12),
            ),
            icon: Badge(
              label: Text(count > 99 ? '99+' : '$count'),
              isLabelVisible: count > 0,
              backgroundColor: const Color(0xffe00020),
              textColor: AppPalette.of(context).onBar,
              child: Icon(Icons.shopping_cart_outlined, size: 24),
            ),
          ),
        ],
      ),
    );
  }
}
