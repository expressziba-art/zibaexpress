import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'seller_language.dart';

/// Nested routes handle their own Back. At the root, return Home before exiting.
class SellerBackGuard extends StatefulWidget {
  const SellerBackGuard({
    super.key,
    required this.home,
    required this.onHome,
    required this.child,
    this.onExit,
  });
  final bool home;
  final VoidCallback onHome;
  final Widget child;
  final VoidCallback? onExit;
  @override
  State<SellerBackGuard> createState() => _SellerBackGuardState();
}

class _SellerBackGuardState extends State<SellerBackGuard> {
  DateTime? lastBack;
  @override
  void didUpdateWidget(covariant SellerBackGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.home != widget.home) lastBack = null;
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (didPop) return;
      if (!widget.home) {
        lastBack = null;
        widget.onHome();
        return;
      }
      final now = DateTime.now();
      if (lastBack != null &&
          now.difference(lastBack!) < const Duration(seconds: 2)) {
        lastBack = null;
        if (widget.onExit != null) {
          widget.onExit!();
        } else {
          SystemNavigator.pop();
        }
        return;
      }
      lastBack = now;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(switch (SellerLanguage.of(context).code) {
            'ar' => 'اضغط رجوع مرة أخرى للخروج',
            'ckb' => 'جارێکی تر گەڕانەوە دابگرە بۆ دەرچوون',
            _ => 'Press Back again to exit',
          }),
        ),
      );
    },
    child: widget.child,
  );
}
