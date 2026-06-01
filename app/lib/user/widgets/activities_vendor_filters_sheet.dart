import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/app_colors.dart';
import 'package:app/user/models/activities_vendor_filters.dart';

/// Bottom sheet: budget, neighborhood, group size, and vendor category filters.
Future<ActivitiesVendorFilters?> showActivitiesVendorFiltersSheet({
  required BuildContext context,
  required ActivitiesVendorFilters initial,
  required List<String> categoryOptions,
  required List<String> neighborhoodOptions,
}) {
  return showModalBottomSheet<ActivitiesVendorFilters>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _ActivitiesVendorFiltersSheet(
      initial: initial,
      categoryOptions: categoryOptions,
      neighborhoodOptions: neighborhoodOptions,
    ),
  );
}

class _ActivitiesVendorFiltersSheet extends StatefulWidget {
  final ActivitiesVendorFilters initial;
  final List<String> categoryOptions;
  final List<String> neighborhoodOptions;

  const _ActivitiesVendorFiltersSheet({
    required this.initial,
    required this.categoryOptions,
    required this.neighborhoodOptions,
  });

  @override
  State<_ActivitiesVendorFiltersSheet> createState() =>
      _ActivitiesVendorFiltersSheetState();
}

class _ActivitiesVendorFiltersSheetState
    extends State<_ActivitiesVendorFiltersSheet> {
  late String _category;
  String? _neighborhood;
  String? _priceRange;
  String? _groupSize;

  @override
  void initState() {
    super.initState();
    _category = widget.initial.category;
    _neighborhood = widget.initial.neighborhood;
    _priceRange = widget.initial.priceRange;
    _groupSize = widget.initial.groupSize;
  }

  void _clearAll() {
    HapticFeedback.lightImpact();
    setState(() {
      _category = ActivitiesVendorFilters.allCategories;
      _neighborhood = null;
      _priceRange = null;
      _groupSize = null;
    });
  }

  void _apply() {
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(
      ActivitiesVendorFilters(
        category: _category,
        neighborhood: _neighborhood,
        priceRange: _priceRange,
        groupSize: _groupSize,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    const chromeBgLight = Color(0xFFF2F2F2);
    const filterTextLight = Color(0xFF777D82);
    final chipBg = isDark ? theme.cardColor : chromeBgLight;
    final chipTextUnselected =
        isDark ? Colors.grey.shade300 : filterTextLight;

    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Material(
      color: theme.scaffoldBackgroundColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 16, 24, 40 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Filters',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 16),
          _FilterSection(
            title: 'Category',
            child: _ChoiceChipRow(
              options: widget.categoryOptions,
              selected: _category,
              chipBg: chipBg,
              chipTextUnselected: chipTextUnselected,
              onSelected: (v) => setState(() => _category = v),
            ),
          ),
          const SizedBox(height: 14),
          _FilterSection(
            title: 'Neighborhood',
            child: widget.neighborhoodOptions.isEmpty
                ? Text(
                    'No areas on file for vendors yet.',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? Colors.grey.shade400
                          : Colors.grey.shade600,
                    ),
                  )
                : _ChoiceChipRow(
                    options: ['Any', ...widget.neighborhoodOptions],
                    selected: _neighborhood ?? 'Any',
                    chipBg: chipBg,
                    chipTextUnselected: chipTextUnselected,
                    onSelected: (v) => setState(
                      () => _neighborhood = v == 'Any' ? null : v,
                    ),
                  ),
          ),
          const SizedBox(height: 14),
          _FilterSection(
            title: 'Price range',
            child: _ChoiceChipRow(
              options: ['Any', ...ActivitiesVendorFilters.priceRangeOptions],
              selected: _priceRange ?? 'Any',
              chipBg: chipBg,
              chipTextUnselected: chipTextUnselected,
              onSelected: (v) =>
                  setState(() => _priceRange = v == 'Any' ? null : v),
            ),
          ),
          const SizedBox(height: 14),
          _FilterSection(
            title: 'Group size',
            child: _ChoiceChipRow(
              options: ActivitiesVendorFilters.groupSizeOptions,
              selected: _groupSize ?? 'Any size',
              chipBg: chipBg,
              chipTextUnselected: chipTextUnselected,
              onSelected: (v) => setState(
                () => _groupSize = v == 'Any size' ? null : v,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _clearAll,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: cs.onSurface,
                    side: BorderSide(
                      color: isDark
                          ? innDarkDivider(0.5)
                          : Colors.grey.shade300,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: const Text('Clear all'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _apply,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: innGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: const Text('Apply'),
                ),
              ),
            ],
          ),
          ],
        ),
      ),
    );
  }
}

class _FilterSection extends StatelessWidget {
  final String title;
  final Widget child;

  const _FilterSection({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class _ChoiceChipRow extends StatelessWidget {
  final List<String> options;
  final String selected;
  final Color chipBg;
  final Color chipTextUnselected;
  final ValueChanged<String> onSelected;

  const _ChoiceChipRow({
    required this.options,
    required this.selected,
    required this.chipBg,
    required this.chipTextUnselected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final label = options[index];
          final isSelected = selected == label;
          return FilterChip(
            label: Text(label),
            selected: isSelected,
            onSelected: (_) => onSelected(label),
            showCheckmark: false,
            labelStyle: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isSelected ? Colors.white : chipTextUnselected,
            ),
            labelPadding: const EdgeInsets.symmetric(horizontal: 2),
            selectedColor: innGreen,
            backgroundColor: isSelected ? innGreen : chipBg,
            side: BorderSide.none,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(29),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          );
        },
      ),
    );
  }
}
