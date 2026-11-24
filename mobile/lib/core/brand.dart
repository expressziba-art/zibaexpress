import 'appearance.dart';
import 'dart:async';
import 'package:flutter/material.dart';

abstract final class Brand {
  static const purple = Color(0xff6528d7),
      coral = Color(0xffff654f),
      ink = Color(0xff171923),
      muted = Color(0xff505d70),
      background = Color(0xfff8f9fc),
      border = Color(0xffececf2);
  static const pastels = [
    Color(0xffeee8ff),
    Color(0xffe8f3ff),
    Color(0xfffff0ed),
    Color(0xfffcebf2),
    Color(0xffe9f8f1),
    Color(0xfffff4df),
    Color(0xfffff0e7),
    Color(0xffeaf1ff),
  ];
  static IconData categoryIcon(String slug) => switch (slug) {
    'electronics' => Icons.devices_outlined,
    'phones' => Icons.smartphone_outlined,
    'computers' => Icons.computer_outlined,
    'gaming' => Icons.sports_esports_outlined,
    'fashion' => Icons.checkroom_outlined,
    'shoes' => Icons.hiking_outlined,
    'bags' => Icons.luggage_outlined,
    'accessories' => Icons.watch_outlined,
    'beauty' => Icons.spa_outlined,
    'home' => Icons.chair_outlined,
    'kitchen' => Icons.kitchen_outlined,
    'appliances' => Icons.local_laundry_service_outlined,
    'kids' => Icons.child_care_outlined,
    'toys' => Icons.toys_outlined,
    'sports' => Icons.sports_basketball_outlined,
    'automotive' => Icons.directions_car_outlined,
    'tools' => Icons.handyman_outlined,
    'garden' => Icons.yard_outlined,
    'office' => Icons.edit_note_outlined,
    'books' => Icons.menu_book_outlined,
    'pets' => Icons.pets_outlined,
    'groceries' => Icons.local_grocery_store_outlined,
    'health' => Icons.favorite_outline,
    'gifts' => Icons.redeem_outlined,
    _ => Icons.category_outlined,
  };
  static String categoryEmoji(String slug) => switch (slug) {
    'electronics' => '📺',
    'phones' => '📱',
    'computers' => '💻',
    'gaming' => '🎮',
    'fashion' => '👕',
    'shoes' => '👟',
    'bags' => '🧳',
    'accessories' => '⌚',
    'beauty' => '💄',
    'home' => '🛋️',
    'kitchen' => '🍳',
    'appliances' => '🧺',
    'kids' => '👶',
    'toys' => '🧸',
    'sports' => '⚽',
    'automotive' => '🚗',
    'tools' => '🔧',
    'garden' => '🌱',
    'office' => '✏️',
    'books' => '📚',
    'pets' => '🐾',
    'groceries' => '🛒',
    'health' => '💚',
    'gifts' => '🎁',
    _ => '✨',
  };
}

class TwirlingWordmark extends StatefulWidget {
  const TwirlingWordmark({super.key});

  @override
  State<TwirlingWordmark> createState() => _TwirlingWordmarkState();
}

class _TwirlingWordmarkState extends State<TwirlingWordmark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _cycle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );
  late final CurvedAnimation _twirl = CurvedAnimation(
    parent: _cycle,
    curve: Curves.easeInOutCubic,
  );

  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _timer?.cancel();
      _timer = null;
      _cycle.reset();
    } else {
      _timer ??= Timer.periodic(const Duration(seconds: 15), (_) {
        if (mounted && TickerMode.valuesOf(context).enabled) {
          _cycle.forward(from: 0);
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _twirl.dispose();
    _cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _twirl,
    child: Wordmark(
      size: 16,
      onDark: AppPalette.of(context).bar.computeLuminance() < .5,
    ),
    builder: (context, child) => Transform(
      alignment: Alignment.center,
      transform: Matrix4.rotationY(_twirl.value * 6.283185307179586),
      child: child,
    ),
  );
}

class Wordmark extends StatelessWidget {
  final double size;
  final bool onDark;
  const Wordmark({super.key, this.size = 27, this.onDark = false});
  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w900,
        letterSpacing: -1.3,
      ),
      children: [
        TextSpan(
          text: 'ziba',
          style: TextStyle(color: onDark ? Colors.white : Brand.purple),
        ),
        const TextSpan(
          text: 'Express',
          style: TextStyle(color: Brand.coral),
        ),
      ],
    ),
  );
}
