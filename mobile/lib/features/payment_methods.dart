import 'package:flutter/material.dart';
import '../core/brand.dart';
import '../core/strings.dart';

class PaymentMethods extends StatelessWidget {
  final String language;
  const PaymentMethods({super.key, required this.language});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        tr(language, 'paymentMethod'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 10),
      for (final method in [
        ('cod', Icons.payments_outlined, true),
        ('fibPayment', Icons.account_balance_outlined, false),
        ('debitPayment', Icons.credit_card_outlined, false),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
            selected: method.$3,
            enabled: method.$3,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: method.$3
                    ? Theme.of(context).colorScheme.primaryContainer
                    : const Color(0xfff8f9fc),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: method.$3
                      ? Theme.of(context).colorScheme.primary
                      : Brand.border,
                ),
              ),
              child: Row(
                children: [
                  if (method.$1 == 'fibPayment')
                    Image.asset(
                      'assets/brands/fib.png',
                      width: 48,
                      height: 24,
                      fit: BoxFit.contain,
                      semanticLabel: 'First Iraqi Bank',
                    )
                  else
                    Icon(
                      method.$2,
                      color: method.$3
                          ? Theme.of(context).colorScheme.primary
                          : Brand.muted,
                      size: 23,
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(language, method.$1),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: method.$3 ? Brand.ink : Brand.muted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          tr(
                            language,
                            method.$3 ? 'payOnReceipt' : 'paymentComingSoon',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Brand.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (method.$3)
                    Icon(
                      Icons.check_circle,
                      color: Theme.of(context).colorScheme.primary,
                      size: 22,
                    ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}
