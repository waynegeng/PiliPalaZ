import 'package:flutter/material.dart';

class SearchText extends StatelessWidget {
  final String searchText;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onLongSelect;

  const SearchText({
    super.key,
    required this.searchText,
    required this.onSelect,
    required this.onLongSelect,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHighest.withOpacity(0.5),
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onSelect(searchText),
        onLongPress: () => onLongSelect(searchText),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          child: Text(searchText,
              style: TextStyle(color: colors.onSurfaceVariant)),
        ),
      ),
    );
  }
}
