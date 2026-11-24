import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Keeps all routes and their overlays above the system navigation controls.
/// Painting this area also supports Android's enforced edge-to-edge mode.
class SystemNavigationArea extends StatelessWidget {
  const SystemNavigationArea({
    super.key,
    required this.color,
    required this.child,
  });

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: color,
        systemNavigationBarDividerColor: color,
        systemNavigationBarIconBrightness: color.computeLuminance() > .5
            ? Brightness.dark
            : Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
      child: ColoredBox(
        color: color,
        child: SafeArea(top: false, left: false, right: false, child: child),
      ),
    );
  }
}
