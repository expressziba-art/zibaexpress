import 'package:flutter/material.dart';

/// Highlights only the currency code, preserving the surrounding amount style.
class CurrencyText extends Text {
  const CurrencyText(
    super.data, {
    super.key,
    super.style,
    super.textAlign,
    super.maxLines,
    super.overflow,
    super.softWrap,
    super.textDirection,
  });
  @override
  Widget build(BuildContext context) {
    final value = data!
        .replaceAllMapped(
          RegExp(r'IQD[\s\u00a0]*(?=[0-9٠-٩۰-۹])'),
          (_) => 'IQD\u00a0\u00a0',
        )
        .replaceAllMapped(
          RegExp(r'([0-9٠-٩۰-۹])[\s\u00a0]*IQD'),
          (match) => '${match[1]}\u00a0\u00a0IQD',
        );
    final parts = value.split('IQD');
    return Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0)
              const TextSpan(
                text: 'IQD',
                style: TextStyle(color: Color(0xfff0142f)),
              ),
            TextSpan(text: parts[i]),
          ],
        ],
      ),
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      softWrap: softWrap,
      textDirection: textDirection,
    );
  }
}
