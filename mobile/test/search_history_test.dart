import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/search_history.dart';

void main() {
  test('Recent searches trim, deduplicate, order and limit history', () {
    expect(rememberSearch(['Phone', 'Shoes'], ' phone '), ['phone', 'Shoes']);
    expect(rememberSearch(['Phone'], '  '), ['Phone']);
    expect(
      rememberSearch(List.generate(10, (i) => 'Term $i'), 'Newest').length,
      8,
    );
    expect(rememberSearch(['سماعات'], ' سماعات '), ['سماعات']);
  });
}
