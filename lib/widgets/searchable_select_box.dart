import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/theme/brand.dart';

/// One option in a [SearchableSelectBox]. [searchText] should carry
/// every spelling the user might type (Burmese + English names, ids).
class SearchableSelectOption {
  const SearchableSelectOption({
    required this.value,
    required this.label,
    this.searchText = '',
  });

  final String value;
  final String label;
  final String searchText;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return label.toLowerCase().contains(q) ||
        searchText.toLowerCase().contains(q) ||
        value.toLowerCase().contains(q);
  }
}

/// Filters [options] by a typed [query] (case-insensitive, matches
/// label / search text / value). Empty query keeps every option.
List<SearchableSelectOption> filterSearchableOptions(
  List<SearchableSelectOption> options,
  String query,
) => [
  for (final option in options)
    if (option.matches(query)) option,
];

/// Select box the user can both search and pick from: tapping it
/// opens a sheet with a search field on top — type to filter, tap
/// an option to select it. Used for the country/city boxes on
/// Explore and in custom-trip create, where the lists are long
/// (249 countries, dozens of cities).
class SearchableSelectBox extends StatelessWidget {
  const SearchableSelectBox({
    super.key,
    required this.label,
    required this.icon,
    required this.value,
    required this.options,
    required this.onChanged,
    this.searchHint = 'ရှာရန်',
    this.emptyText = 'မတွေ့ပါ',
  });

  final String label;
  final IconData icon;

  /// Currently selected option value ('' is a valid value, e.g.
  /// "all cities").
  final String value;
  final List<SearchableSelectOption> options;
  final ValueChanged<String> onChanged;
  final String searchHint;
  final String emptyText;

  String get _selectedLabel {
    for (final option in options) {
      if (option.value == value) return option.label;
    }
    return value;
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _SearchableSelectSheet(
        label: label,
        value: value,
        options: options,
        searchHint: searchHint,
        emptyText: emptyText,
      ),
    );
    if (picked != null && picked != value) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(
        color: Brand.terracotta.withValues(alpha: 0.45),
      ),
    );
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _open(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Brand.terracotta),
          suffixIcon: const Icon(
            Icons.expand_more,
            color: Brand.terracotta,
          ),
          filled: true,
          fillColor: Brand.cream,
          border: border,
          enabledBorder: border,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: Brand.terracotta,
              width: 1.6,
            ),
          ),
        ),
        child: Text(
          _selectedLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _SearchableSelectSheet extends StatefulWidget {
  const _SearchableSelectSheet({
    required this.label,
    required this.value,
    required this.options,
    required this.searchHint,
    required this.emptyText,
  });

  final String label;
  final String value;
  final List<SearchableSelectOption> options;
  final String searchHint;
  final String emptyText;

  @override
  State<_SearchableSelectSheet> createState() =>
      _SearchableSelectSheetState();
}

class _SearchableSelectSheetState extends State<_SearchableSelectSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = filterSearchableOptions(widget.options, _query);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: TextField(
                autofocus: true,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  prefixIcon: const Icon(
                    Icons.search,
                    color: Brand.terracotta,
                  ),
                  hintText: '${widget.label} ${widget.searchHint}',
                  filled: true,
                  fillColor: Brand.cream,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: Brand.terracotta.withValues(alpha: 0.45),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(child: Text(widget.emptyText))
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final option = filtered[index];
                        final selected = option.value == widget.value;
                        return ListTile(
                          title: Text(option.label),
                          trailing: selected
                              ? const Icon(
                                  Icons.check_circle,
                                  color: Brand.terracotta,
                                )
                              : null,
                          selected: selected,
                          onTap: () =>
                              Navigator.of(context).pop(option.value),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
