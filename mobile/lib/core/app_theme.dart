import 'package:flutter/material.dart';
import 'brand.dart';
import 'appearance.dart';

ThemeData customerTheme({
  AppColorTheme colorTheme = AppColorTheme.defaultTheme,
}) {
  const corners = BorderRadius.all(Radius.circular(14));
  const shape = RoundedRectangleBorder(borderRadius: corners);
  const actionSize = Size(48, 48);
  const actionLabel = TextStyle(
    fontSize: 14,
    height: 1.3,
    fontWeight: FontWeight.w700,
  );
  final palette = colorTheme.palette;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: palette.primary,
        brightness: Brightness.light,
      ).copyWith(
        primary: palette.primary,
        onPrimary: Colors.white,
        secondary: Brand.coral,
        onSecondary: Brand.ink,
        onSurfaceVariant: Brand.muted,
        surface: Colors.white,
        onSurface: Brand.ink,
        outline: Brand.border,
      );
  final border = OutlineInputBorder(
    borderRadius: corners,
    borderSide: const BorderSide(color: Color(0xffdedee8)),
  );
  return ThemeData(
    useMaterial3: true,
    extensions: [palette],
    colorScheme: scheme,
    scaffoldBackgroundColor: Brand.background,
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        fontSize: 28,
        height: 1.2,
        fontWeight: FontWeight.w800,
        letterSpacing: -.5,
      ),
      titleLarge: TextStyle(
        fontSize: 21,
        height: 1.3,
        fontWeight: FontWeight.w800,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        height: 1.4,
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: TextStyle(fontSize: 16, height: 1.5),
      bodyMedium: TextStyle(fontSize: 14, height: 1.5),
      labelLarge: actionLabel,
    ).apply(bodyColor: Brand.ink, displayColor: Brand.ink),
    appBarTheme: const AppBarTheme(
      backgroundColor: Brand.background,
      foregroundColor: Brand.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        color: Brand.ink,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: palette.primary, width: 1.6),
      ),
      labelStyle: const TextStyle(color: Brand.muted, fontSize: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: actionSize,
        textStyle: actionLabel,
        shape: shape,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        textStyle: actionLabel,
        minimumSize: actionSize,
        side: const BorderSide(color: Brand.border),
        shape: shape,
      ),
    ),
    iconTheme: const IconThemeData(size: 22, color: Brand.ink),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(iconSize: 22),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: actionSize,
        textStyle: actionLabel,
        shape: shape,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: actionSize,
        textStyle: actionLabel,
        shape: shape,
      ),
    ),
    dialogTheme: const DialogThemeData(shape: shape),
    cardTheme: CardThemeData(
      elevation: 0,
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: corners,
        side: const BorderSide(color: Brand.border),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: Brand.border,
      space: 24,
      thickness: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Brand.ink,
      shape: shape,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.bar,
      indicatorColor: palette.selection,
      surfaceTintColor: Colors.transparent,
      height: 54,
      labelTextStyle: const WidgetStatePropertyAll(
        TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
  );
}

class ContentList extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final double maxWidth;
  const ContentList({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.all(24),
    this.maxWidth = 720,
  });
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: ListView(padding: padding, children: children),
    ),
  );
}
