class SearchSuggestItem {
  const SearchSuggestItem(this.term, this.name);

  /// Plain query for navigation and optional marked-up label for display.
  final String term;
  final String name;

  static List<SearchSuggestItem> fromResult(dynamic result) {
    final tags = result is Map ? result['tag'] : null;
    if (tags is! List) return const [];
    final items = <SearchSuggestItem>[];
    final seen = <String>{};
    for (final entry in tags.whereType<Map>()) {
      final term = entry['term'] ?? entry['value'];
      if (term is! String || term.trim().isEmpty || !seen.add(term.trim())) {
        continue;
      }
      final name = entry['name'];
      items.add(SearchSuggestItem(
          term.trim(), name is String && name.isNotEmpty ? name : term.trim()));
    }
    return items;
  }
}
