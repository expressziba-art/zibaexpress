import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'seller_registration.dart';
import 'seller_config.dart';
import 'seller_auth.dart';
import 'seller_language.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = sellerSupabaseUrl;
  const key = sellerSupabaseKey;
  final configured = url.isNotEmpty && key.isNotEmpty;
  runApp(
    ProviderScope(
      child: MaterialApp(
        title: 'ZibaExpress Sellers',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff5420b9)),
          inputDecorationTheme: const InputDecorationTheme(
            border: OutlineInputBorder(),
          ),
        ),
        builder: (context, child) => SellerLanguageGate(child: child!),
        home: configured
            ? const SellerStartup()
            : const Scaffold(
                body: Center(
                  child: Text(
                    'Supply the ZibaExpress Supabase configuration to start.',
                  ),
                ),
              ),
      ),
    ),
  );
}

class SellerStartup extends StatefulWidget {
  const SellerStartup({super.key, this.initialize, this.ready});
  final Future<void> Function()? initialize;
  final Widget? ready;
  @override
  State<SellerStartup> createState() => _SellerStartupState();
}

class _SellerStartupState extends State<SellerStartup> {
  late Future<void> initialization = initialize();
  late Future<void> startup = waitForStartup();
  bool initializationFailed = false;
  Future<void> waitForStartup() =>
      initialization.timeout(const Duration(seconds: 20));
  void retryStartup() {
    if (initializationFailed) {
      initializationFailed = false;
      initialization = initialize();
    }
    setState(() { startup = waitForStartup(); });
  }

  Future<void> initialize() async {
    try {
      if (widget.initialize != null) return await widget.initialize!();
      await Supabase.initialize(
        url: sellerSupabaseUrl,
        publishableKey: sellerSupabaseKey,
        authOptions: FlutterAuthClientOptions(
          localStorage: SharedPreferencesLocalStorage(
            persistSessionKey: 'zibaexpress-sellers-session',
          ),
        ),
      );
    } catch (_) {
      initializationFailed = true;
      if (widget.initialize == null) await Supabase.instance.dispose();
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: startup,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 40),
                  const SizedBox(height: 16),
                  const SellerText(
                    'Could not start the seller app. Check your connection and try again.',
                  ),
                  FilledButton(
                    onPressed: retryStartup,
                    child: const SellerText('Retry'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      return widget.ready ??
          const SellerRecoveryGate(child: SellerRegistrationScreen());
    },
  );
}


