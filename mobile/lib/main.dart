import 'package:ziba_chat/ziba_chat.dart';
import 'features/buyer_auth.dart';
import 'features/order_details.dart';
import 'features/buyer_questions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/store.dart';
import 'core/push_service.dart';
import 'core/app_theme.dart';
import 'core/appearance.dart';
import 'core/system_navigation_area.dart';
import 'features/app_settings.dart';
import 'features/offers.dart';
import 'core/app_config.dart';
import 'core/strings.dart';
import 'core/sorani_localizations.dart';
import 'features/checkout.dart';
import 'features/product_details.dart';
import 'features/public_shop.dart';
import 'features/storefront.dart';
import 'features/account.dart';
import 'features/notifications.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  if (url.isEmpty || key.isEmpty) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Set SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY using --dart-define.',
            ),
          ),
        ),
      ),
    );
    return;
  }
  late final AppConfig config;
  try {
    config = AppConfig.validate(url, key);
  } on FormatException catch (error) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(error.message.toString()),
            ),
          ),
        ),
      ),
    );
    return;
  }
  await Supabase.initialize(
    url: config.url,
    publishableKey: config.publishableKey,
  );
  db.auth.onAuthStateChange.listen((event) {
    if (event.event == AuthChangeEvent.passwordRecovery) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => router.go('/recover-password'),
      );
    }
  });
  await PushService.initialize();
  runApp(const ProviderScope(child: ZibaApp()));
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => PushService.instance?.start(openNotificationFromApp),
  );
}

final router = GoRouter(
  routes: [
    GoRoute(
      path: '/recover-password',
      builder: (c, s) => const BuyerAuthScreen(recovery: true),
    ),
    GoRoute(
      path: '/',
      builder: (c, s) => Shop(
        key: ValueKey((
          s.uri.queryParameters['tab'],
          s.uri.queryParameters['category'],
        )),
        initialCategory: s.uri.queryParameters['category'],
        initialTab: int.tryParse(s.uri.queryParameters['tab'] ?? '0') ?? 0,
      ),
      routes: [
        GoRoute(
          path: 'chat/:id',
          builder: (c, s) => Consumer(
            builder: (c, ref, _) => ProductChat(
              client: db,
              language: ref.watch(localeProvider),
              conversationId: s.pathParameters['id'],
            ),
          ),
        ),
        GoRoute(path: 'inbox', builder: (c, s) => const BuyerInbox()),
        GoRoute(path: 'offers', builder: (c, s) => const OffersScreen()),
        GoRoute(
          path: 'shop/:id',
          builder: (c, s) => PublicShop(id: s.pathParameters['id']!),
        ),
        GoRoute(
          path: 'order/:id',
          builder: (c, s) => CustomerOrderScreen(id: s.pathParameters['id']!),
        ),
        GoRoute(
          path: 'account',
          builder: (c, s) => const AccountScreen(),
          routes: [
            GoRoute(
              path: 'settings',
              builder: (c, s) => const AppSettingsScreen(),
              routes: [
                GoRoute(
                  path: 'appearance',
                  builder: (c, s) => const AppearanceScreen(),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: 'notifications',
          builder: (c, s) => const NotificationsScreen(),
        ),
        GoRoute(path: 'checkout', builder: (c, s) => const CheckoutScreen()),
        GoRoute(
          path: 'product/:id',
          builder: (c, s) => ProductScreen(id: s.pathParameters['id']!),
        ),
      ],
    ),
  ],
);

class ZibaApp extends ConsumerWidget {
  const ZibaApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final reduceMotion = ref.watch(reducedMotionProvider);
    return MaterialApp.router(
      title: 'ZibaExpress',
      scaffoldMessengerKey: notificationMessenger,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations:
              reduceMotion || MediaQuery.disableAnimationsOf(context),
        ),
        child: SystemNavigationArea(
          color: AppPalette.of(context).bar,
          child: OrderUpdatesMonitor(
            openNotification: openNotificationFromApp,
            child: child ?? const SizedBox(),
          ),
        ),
      ),
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      locale: Locale(locale),
      supportedLocales: const [Locale('en'), Locale('ar'), Locale('ckb')],
      localizationsDelegates: const [
        SoraniMaterialDelegate(),
        SoraniWidgetsDelegate(),
        SoraniCupertinoDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: customerTheme(colorTheme: ref.watch(appearanceProvider)),
    );
  }
}

String money(int value, String locale) => NumberFormat.currency(
  locale: locale == 'ckb' ? 'ar_IQ' : locale,
  name: 'IQD',
  decimalDigits: 0,
).format(value);
void reportError(BuildContext context, String locale) => ScaffoldMessenger.of(
  context,
).showSnackBar(SnackBar(content: Text(tr(locale, 'error'))));

class ProductImage extends StatefulWidget {
  final String url;
  final BoxFit fit;
  const ProductImage({super.key, required this.url, this.fit = BoxFit.contain});
  @override
  State<ProductImage> createState() => _ProductImageState();
}

class _ProductImageState extends State<ProductImage> {
  int attempt = 0;
  @override
  Widget build(BuildContext context) {
    if (widget.url.isEmpty) {
      return const ColoredBox(
        color: Color(0xffeeeaf7),
        child: Center(
          child: Icon(Icons.inventory_2_outlined, color: Color(0xff686678)),
        ),
      );
    }
    return ColoredBox(
      color: const Color(0xffeeedf3),
      child: Image.network(
        widget.url,
        key: ValueKey((widget.url, attempt)),
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        fit: widget.fit,
        cacheWidth: 700,
        frameBuilder: (context, image, frame, synchronous) {
          if (synchronous || MediaQuery.disableAnimationsOf(context)) {
            return image;
          }
          return AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            child: image,
          );
        },
        errorBuilder: (context, error, stack) => Center(
          child: IconButton(
            tooltip: tr(Localizations.localeOf(context).languageCode, 'retry'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => setState(() => attempt++),
          ),
        ),
      ),
    );
  }
}

final detailProvider = FutureProvider.autoDispose.family<Json, String>(
  (ref, id) async => await db
      .from('products')
      .select('*,product_variants(*),product_images(*)')
      .eq('id', id)
      .single(),
);

void openNotificationFromApp(Json row) {
  final context = router.routerDelegate.navigatorKey.currentContext;
  if (context == null) return;
  final container = ProviderScope.containerOf(context, listen: false);
  openBuyerNotification(
    row,
    navigate: (route) => router.push(route),
    refresh: () {
      container.invalidate(customerNotificationsProvider);
      container.invalidate(customerOrderProvider);
    },
    onError: () {
      notificationMessenger.currentState?.showSnackBar(
        SnackBar(
          content: Text(tr(container.read(localeProvider), 'networkHelp')),
        ),
      );
    },
  );
}
