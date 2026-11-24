import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'store.dart';

enum AppColorTheme {
  purple,
  blue,
  teal,
  rose,
  midnight,
  darkOlive,
  darkPink,
  black,
  white;

  static const defaultTheme = black;

  static AppColorTheme parse(String? value) => values.firstWhere(
    (theme) => theme.name == value,
    orElse: () => defaultTheme,
  );

  AppPalette get palette => switch (this) {
    black => const AppPalette(
      Color(0xff202020),
      Color(0xff080808),
      Color(0xffe7e7e7),
    ),
    white => const AppPalette(
      Color(0xff303030),
      Color(0xffffffff),
      Color(0xfff5f5f5),
    ),
    purple => const AppPalette(
      Color(0xff6528d7),
      Color(0xff5420b9),
      Color(0xffe7def5),
    ),
    blue => const AppPalette(
      Color(0xff205cbd),
      Color(0xff174594),
      Color(0xffe3edfa),
    ),
    teal => const AppPalette(
      Color(0xff076e65),
      Color(0xff065f58),
      Color(0xffdeefeb),
    ),
    rose => const AppPalette(
      Color(0xffb32b67),
      Color(0xff8e2052),
      Color(0xfff6e1ea),
    ),
    midnight => const AppPalette(
      Color(0xff39465e),
      Color(0xff222d42),
      Color(0xffe4e8ef),
    ),
    darkOlive => const AppPalette(
      Color(0xff536033),
      Color(0xff333d24),
      Color(0xffe8ebdd),
    ),
    darkPink => const AppPalette(
      Color(0xffb82c69),
      Color(0xffbb326d),
      Color(0xffffe3ef),
    ),
  };
}

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color primary, bar, canvas;
  const AppPalette(this.primary, this.bar, this.canvas);
  Color get onBar =>
      bar.computeLuminance() > .5 ? const Color(0xff171717) : Colors.white;
  Color get selection => Color.lerp(bar, Colors.white, .18)!;
  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ??
      AppColorTheme.defaultTheme.palette;
  @override
  AppPalette copyWith({Color? primary, Color? bar, Color? canvas}) =>
      AppPalette(
        primary ?? this.primary,
        bar ?? this.bar,
        canvas ?? this.canvas,
      );
  @override
  AppPalette lerp(covariant AppPalette? other, double t) => other == null
      ? this
      : AppPalette(
          Color.lerp(primary, other.primary, t)!,
          Color.lerp(bar, other.bar, t)!,
          Color.lerp(canvas, other.canvas, t)!,
        );
}

// Device preference: available to guests and kept across sign-ins.
final appearanceProvider = NotifierProvider<AppearanceState, AppColorTheme>(
  AppearanceState.new,
);

class AppearanceState extends Notifier<AppColorTheme> {
  bool _changed = false;
  @override
  AppColorTheme build() {
    _load();
    return AppColorTheme.defaultTheme;
  }

  Future<void> _load() async {
    try {
      final saved = await preferences.getString('appearance_color_theme');
      if (!_changed) state = AppColorTheme.parse(saved);
    } catch (_) {
      /* The default theme works without local storage. */
    }
  }

  Future<void> select(AppColorTheme value) async {
    _changed = true;
    await preferences.setString('appearance_color_theme', value.name);
    state = value;
  }
}

final reducedMotionProvider = NotifierProvider<ReducedMotionState, bool>(
  ReducedMotionState.new,
);

class ReducedMotionState extends Notifier<bool> {
  bool changed = false;
  @override
  bool build() {
    Future.microtask(() async {
      try {
        final saved = await preferences.getBool('reduce_motion');
        if (ref.mounted && !changed) state = saved ?? false;
      } catch (_) {}
    });
    return false;
  }

  Future<void> select(bool value) async {
    changed = true;
    await preferences.setBool('reduce_motion', value);
    if (ref.mounted) state = value;
  }
}
