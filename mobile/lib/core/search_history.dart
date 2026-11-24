List<String> rememberSearch(List<String> previous, String input) {
  final term = input.trim();
  if (term.isEmpty) return previous;
  return [
    term,
    ...previous.where((s) => s.toLowerCase() != term.toLowerCase()),
  ].take(8).toList();
}
