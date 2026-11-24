import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/store.dart';
import 'account_hub.dart';
import 'live_account.dart';
import 'buyer_auth.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(demoModeProvider)) return const AccountHub();
    ref.watch(sessionProvider);
    return db.auth.currentUser != null
        ? const LiveAccountHub()
        : const BuyerAuthScreen();
  }
}
