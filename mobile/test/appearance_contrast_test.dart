import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/app_theme.dart';
import 'package:zibaexpress/core/appearance.dart';

void main() {
  for (final appearance in AppColorTheme.values) {
    test('${appearance.name} text contrasts with its surfaces', () {
      final colors = customerTheme(colorTheme: appearance).colorScheme;
      final palette = appearance.palette;
      for (final pair in [
        (colors.onPrimary, colors.primary),
        (colors.onSecondary, colors.secondary),
        (palette.onBar, palette.bar),
        (colors.primary, palette.canvas),
        (colors.onSurfaceVariant, palette.canvas),
        (colors.onSurface, colors.surface),
      ]) {
        final values = [pair.$1.computeLuminance(), pair.$2.computeLuminance()]
          ..sort();
        expect(
          (values.last + .05) / (values.first + .05),
          greaterThanOrEqualTo(4.5),
          reason: '$pair',
        );
      }
    });
  }
}
