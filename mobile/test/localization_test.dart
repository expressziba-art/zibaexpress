import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/strings.dart';

void main() {
  test('All UI messages exist for the three launch languages', () {
    for (final row in translations.entries) {
      expect(row.value.length, 3, reason: row.key);
      for (final text in row.value) {
        expect(text.trim(), isNotEmpty, reason: row.key);
      }
    }
  });
}
