import 'seller_push.dart';
import 'seller_language.dart';
import 'seller_back_guard.dart';

import 'package:flutter/material.dart';

import 'seller_auth.dart';
import 'seller_products.dart';
import 'seller_product_preview.dart';
import 'seller_orders.dart';
import 'seller_product_editor.dart';
import 'seller_banners.dart';
import 'seller_business_dashboard.dart';
import 'seller_wallet.dart';
import 'shop_profile_editor.dart';
import 'seller_questions.dart';
import 'seller_notifications.dart';

class SellerDashboard extends StatefulWidget {
  const SellerDashboard({
    super.key,
    required this.store,
    required this.onRefresh,
  });

  final Map<String, dynamic> store;
  final VoidCallback onRefresh;

  @override
  State<SellerDashboard> createState() => _SellerDashboardState();
}

class _SellerDashboardState extends State<SellerDashboard> {
  final push = SellerPush();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      push.start(SellerLanguage.of(context).code, (id) {
        if (mounted) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  SellerNotifications(store: widget.store, notificationId: id),
            ),
          );
        }
      });
    });
  }

  @override
  void dispose() {
    push.dispose();
    super.dispose();
  }

  int selectedTab = 2;
  String productQuery = '';

  late Future<List<Map<String, dynamic>>> listings = loadListings();

  Future<List<Map<String, dynamic>>> loadListings() async {
    final all = <Map<String, dynamic>>[];
    const pageSize = 500;
    for (var offset = 0; ; offset += pageSize) {
      final page = await db
          .from('seller_product_submissions')
          .select()
          .not('status', 'in', '(archived,deleted)')
          .eq('seller_id', db.auth.currentUser!.id)
          .order('created_at', ascending: false)
          .order('id')
          .range(offset, offset + pageSize - 1);
      all.addAll(page);
      if (page.length < pageSize) return all;
    }
  }

  Future<void> showSettings(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            leading: const Icon(Icons.storefront_outlined),
            title: const SellerText('Store information'),
            subtitle: SellerText(widget.store['store_name'] as String),
          ),
          ListTile(
            leading: const Icon(Icons.location_on_outlined),
            title: const SellerText('Pickup city'),
            subtitle: SellerText(widget.store['city'] as String),
          ),
          ListTile(
            leading: const Icon(Icons.phone_outlined),
            title: const SellerText('Contact phone'),
            subtitle: SellerText(widget.store['phone'] as String),
          ),
          ListTile(
            leading: const Icon(Icons.refresh),
            title: const SellerText('Refresh store information'),
            onTap: () {
              Navigator.pop(sheetContext);
              widget.onRefresh();
            },
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = SellerLanguage.of(context);
    final palette = sellerPalettes[settings.appearance];
    return SellerBackGuard(
      home: selectedTab == 0,
      onHome: () => setState(() => selectedTab = 0),
      child: Scaffold(
        backgroundColor: palette.$3,
        bottomNavigationBar: NavigationBar(
          height: 52,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
          backgroundColor: palette.$2,
          surfaceTintColor: Colors.transparent,
          indicatorColor: Colors.white,
          selectedIndex: selectedTab,
          destinations: [
            NavigationDestination(
              icon: const IconTheme(
                data: IconThemeData(color: Colors.white),
                child: _TabIcon(0),
              ),
              selectedIcon: IconTheme(
                data: IconThemeData(color: palette.$2),
                child: _TabIcon(0),
              ),
              label: SellerLanguage.translate(context, 'Home'),
            ),
            NavigationDestination(
              icon: const IconTheme(
                data: IconThemeData(color: Colors.white),
                child: _TabIcon(1),
              ),
              selectedIcon: IconTheme(
                data: IconThemeData(color: palette.$2),
                child: _TabIcon(1),
              ),
              label: SellerLanguage.translate(context, 'Products'),
            ),
            NavigationDestination(
              icon: const IconTheme(
                data: IconThemeData(color: Colors.white),
                child: _TabIcon(7),
              ),
              selectedIcon: IconTheme(
                data: IconThemeData(color: palette.$2),
                child: _TabIcon(7),
              ),
              label: settings.code == 'ar'
                  ? 'لوحة التحكم'
                  : settings.code == 'ckb'
                  ? 'داشبۆرد'
                  : 'Dashboard',
            ),
            NavigationDestination(
              icon: const IconTheme(
                data: IconThemeData(color: Colors.white),
                child: _TabIcon(8),
              ),
              selectedIcon: IconTheme(
                data: IconThemeData(color: palette.$2),
                child: _TabIcon(8),
              ),
              label: settings.code == 'ar'
                  ? 'الطلبات'
                  : settings.code == 'ckb'
                  ? 'داواکارییەکان'
                  : 'Orders',
            ),
            NavigationDestination(
              icon: const IconTheme(
                data: IconThemeData(color: Colors.white),
                child: _TabIcon(2),
              ),
              selectedIcon: IconTheme(
                data: IconThemeData(color: palette.$2),
                child: _TabIcon(2),
              ),
              label: SellerLanguage.translate(context, 'Profile'),
            ),
          ],
          onDestinationSelected: (index) async {
            setState(() {
              selectedTab = index;
              if (index == 0) listings = loadListings();
            });
          },
        ),
        appBar: AppBar(
          backgroundColor: palette.$2,
          foregroundColor: Colors.white,
          title: selectedTab == 4
              ? const SellerText("Profile")
              : const Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'ziba',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                      TextSpan(
                        text: 'Express',
                        style: TextStyle(
                          color: Color(0xffffa442),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      TextSpan(text: '  |  Sellers'),
                    ],
                  ),
                ),
          actions: [
            if (selectedTab == 4)
              IconButton(
                style: IconButton.styleFrom(foregroundColor: Colors.white),
                tooltip: SellerLanguage.translate(context, 'Settings'),
                icon: const _TabIcon(3),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) {
                      final settings = SellerLanguage.of(context);
                      final theme = Theme.of(context);
                      return Scaffold(
                        appBar: AppBar(title: const SellerText('Settings')),
                        body: ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SellerText(
                                      'Appearance',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        for (final (index, color)
                                            in sellerPalettes.indexed)
                                          ChoiceChip(
                                            avatar: CircleAvatar(
                                              backgroundColor: color.$2,
                                            ),
                                            label: SellerText(color.$1),
                                            selected:
                                                index == settings.appearance,
                                            onSelected: (_) =>
                                                settings.setAppearance(index),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: DropdownButtonFormField<String>(
                                  initialValue: settings.code,
                                  decoration: InputDecoration(
                                    prefixIcon: const Icon(Icons.language),
                                    labelText: SellerLanguage.translate(
                                      context,
                                      'Language',
                                    ),
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'en',
                                      child: Text('English'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'ar',
                                      child: Text('العربية'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'ckb',
                                      child: Text('کوردیی سۆرانی'),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    if (value != null) {
                                      settings.setLanguage(value);
                                    }
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ListTile(
                              leading: const _TabIcon(4),
                              title: const SellerText('Sign out'),
                              onTap: () async {
                                Navigator.of(context).pop();
                                await SellerPush.unregister();
                                await db.auth.signOut();
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            if (selectedTab == 0) ...[
              const SellerMessagesButton(),
              SellerNotificationBell(store: widget.store),
            ],
          ],
        ),
        body: IndexedStack(
          index: selectedTab,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: double.infinity),
                child: ListView(
                  key: const PageStorageKey('seller-home'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 12,
                  ),
                  children: [
                    TextField(
                      onChanged: (value) => setState(
                        () => productQuery = value.trim().toLowerCase(),
                      ),
                      decoration: InputDecoration(
                        hintText: settings.code == 'ar'
                            ? 'ابحث في منتجاتك'
                            : settings.code == 'ckb'
                            ? 'بەدوای کاڵاکانت بگەڕێ'
                            : 'Search your products',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const SellerBanners(),
                    const SizedBox(height: 20),
                    SellerText(
                      'Listing activity',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    FutureBuilder<List<Map<String, dynamic>>>(
                      future: listings,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return OutlinedButton(
                            onPressed: () =>
                                setState(() { listings = loadListings(); }),
                            child: const SellerText(
                              'Could not load listing activity. Retry',
                            ),
                          );
                        }
                        final rows = snapshot.data;
                        return Row(
                          spacing: 6,

                          children: [
                            for (final (label, status, icon) in [
                              ('Pending', 'pending', Icons.schedule),
                              (
                                'Approved',
                                'approved',
                                Icons.check_circle_outline,
                              ),
                              ('Rejected', 'rejected', Icons.feedback_outlined),
                            ])
                              Expanded(
                                child: Card(
                                  color: Colors.white,
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          icon,
                                          color: theme.colorScheme.primary,
                                        ),
                                        const SizedBox(height: 8),
                                        SellerText(
                                          rows == null
                                              ? '…'
                                              : rows
                                                    .where(
                                                      (row) =>
                                                          row['status'] ==
                                                          status,
                                                    )
                                                    .length
                                                    .toString(),
                                          style: theme.textTheme.headlineSmall,
                                        ),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: SellerText(label),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    SellerText(
                      productQuery.isEmpty
                          ? 'Recently added'
                          : (settings.code == 'ar'
                                ? 'نتائج البحث في المتجر'
                                : settings.code == 'ckb'
                                ? 'ئەنجامی گەڕان لە فرۆشگا'
                                : 'Store search results'),
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    FutureBuilder<List<Map<String, dynamic>>>(
                      future: listings,
                      builder: (context, snapshot) {
                        final rows = snapshot.data;
                        if (snapshot.hasError) {
                          return TextButton.icon(
                            onPressed: () => setState(() {
                              listings = loadListings();
                            }),
                            icon: const Icon(Icons.refresh),
                            label: const SellerText('Retry'),
                          );
                        }
                        if (rows == null) return const SellerProductGrid();
                        if (rows.isEmpty) {
                          return Column(
                            children: [
                              const Icon(Icons.inventory_2_outlined, size: 40),
                              const SellerText(
                                'Add your first product to see it here.',
                              ),
                              FilledButton.icon(
                                icon: const Icon(Icons.add),
                                label: const SellerText('Add product'),
                                onPressed: () async {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const SellerProductEditor(),
                                    ),
                                  );
                                  if (mounted) {
                                    setState(() {
                                      listings = loadListings();
                                    });
                                  }
                                },
                              ),
                            ],
                          );
                        }
                        final filteredRows = rows
                            .where(
                              (row) => '${row['name']}'.toLowerCase().contains(
                                productQuery,
                              ),
                            )
                            .toList();
                        if (filteredRows.isEmpty) {
                          return Text(
                            settings.code == 'ar'
                                ? 'لا توجد منتجات مطابقة'
                                : settings.code == 'ckb'
                                ? 'هیچ کاڵایەک نەدۆزرایەوە'
                                : 'No matching products',
                          );
                        }
                        return SellerProductGrid(
                          rows: filteredRows,
                          onChanged: () => setState(() {
                            listings = loadListings();
                          }),
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    SellerText(
                      'Quick actions',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.inventory_2_outlined),
                        title: const SellerText('Products'),
                        subtitle: const SellerText(
                          'Submit listings and track review status',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => setState(() => selectedTab = 1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SellerProducts(),
            SellerBusinessDashboard(
              store: widget.store,
              storeName: widget.store['store_name'] as String,
              onProducts: () => setState(() => selectedTab = 1),
              onOrders: () => setState(() => selectedTab = 3),
              onAddProduct: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SellerProductEditor(),
                ),
              ),
            ),
            SellerOrders(store: widget.store),
            ListView(
              padding: const EdgeInsets.all(20),
              children: [
                ListTile(
                  leading: const Icon(Icons.storefront_outlined),
                  title: Text(widget.store['store_name'] as String),
                  subtitle: Text(
                    shopText(
                      context,
                      'Edit public shop',
                      'تعديل المتجر العام',
                      'دەستکاری فرۆشگای گشتی',
                    ),
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () async {
                    final saved = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => ShopProfileEditor(store: widget.store),
                      ),
                    );
                    if (mounted && saved == true) widget.onRefresh();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: Text(switch (SellerLanguage.of(context).code) {
                    'ar' => 'الأرباح والمحفظة',
                    'ckb' => 'داهات و جزدان',
                    _ => 'Earnings & wallet',
                  }),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SellerWallet(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TabIcon extends StatelessWidget {
  const _TabIcon(this.tab);
  final int tab;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(24, 24),
    painter: _TabIconPainter(tab, IconTheme.of(context).color ?? Colors.black),
  );
}

class _TabIconPainter extends CustomPainter {
  const _TabIconPainter(this.tab, this.color);
  final int tab;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    if (tab == 8) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(4, 3, 20, 21),
          const Radius.circular(2),
        ),
        pen,
      );
      for (final y in [8.0, 12.0, 16.0]) {
        canvas.drawLine(Offset(8, y), Offset(16, y), pen);
      }
    } else if (tab == 7) {
      for (final rect in [
        const Rect.fromLTRB(3, 13, 7, 21),
        const Rect.fromLTRB(10, 8, 14, 21),
        const Rect.fromLTRB(17, 3, 21, 21),
      ]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(1)),
          pen,
        );
      }
    } else if (tab == 3) {
      canvas.drawCircle(const Offset(12, 12), 7, pen);
      canvas.drawCircle(const Offset(12, 12), 2.5, pen);
      for (var tooth = 0; tooth < 8; tooth++) {
        canvas.save();
        canvas.translate(12, 12);
        canvas.rotate(tooth * 0.7853981634);
        canvas.drawLine(const Offset(0, -7), const Offset(0, -10), pen);
        canvas.restore();
      }
    } else if (tab == 5) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(2, 5, 22, 20),
          const Radius.circular(2),
        ),
        pen,
      );
      canvas.drawPath(
        Path()
          ..moveTo(3, 7)
          ..lineTo(12, 14)
          ..lineTo(21, 7),
        pen,
      );
    } else if (tab == 6) {
      canvas.drawPath(
        Path()
          ..moveTo(4, 18)
          ..lineTo(6, 15)
          ..lineTo(6, 10)
          ..cubicTo(6, 2, 18, 2, 18, 10)
          ..lineTo(18, 15)
          ..lineTo(20, 18)
          ..close(),
        pen,
      );
      canvas.drawArc(const Rect.fromLTRB(9, 16, 15, 22), 0, 3.14, false, pen);
    } else if (tab == 4) {
      canvas.drawPath(
        Path()
          ..moveTo(11, 4)
          ..lineTo(4, 4)
          ..lineTo(4, 20)
          ..lineTo(11, 20),
        pen,
      );
      canvas.drawPath(
        Path()
          ..moveTo(9, 12)
          ..lineTo(21, 12)
          ..moveTo(17, 8)
          ..lineTo(21, 12)
          ..lineTo(17, 16),
        pen,
      );
    } else if (tab == 2) {
      canvas.drawCircle(const Offset(12, 7), 4, pen);
      canvas.drawArc(
        const Rect.fromLTRB(4, 14, 20, 28),
        3.14,
        3.14,
        false,
        pen,
      );
    } else if (tab == 1) {
      canvas.drawRect(const Rect.fromLTRB(3, 5, 21, 21), pen);
      canvas.drawLine(const Offset(9, 5), const Offset(9, 12), pen);
      canvas.drawLine(const Offset(15, 5), const Offset(15, 12), pen);
      canvas.drawLine(const Offset(9, 12), const Offset(15, 12), pen);
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(2, 11)
          ..lineTo(12, 3)
          ..lineTo(22, 11)
          ..lineTo(20, 11)
          ..lineTo(20, 21)
          ..lineTo(4, 21)
          ..lineTo(4, 11)
          ..close(),
        pen,
      );
      canvas.drawRect(const Rect.fromLTRB(10, 14, 14, 21), pen);
    }
  }

  @override
  bool shouldRepaint(_TabIconPainter oldDelegate) =>
      tab != oldDelegate.tab || color != oldDelegate.color;
}
