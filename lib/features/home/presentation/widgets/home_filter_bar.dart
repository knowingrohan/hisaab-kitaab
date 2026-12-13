import 'package:flutter/material.dart';

import 'package:hisaab_kitaab/core/models/society.dart';
import 'package:hisaab_kitaab/core/theme/app_colors.dart';
import 'package:hisaab_kitaab/features/home/ledger_view.dart';
import 'package:hisaab_kitaab/shared/widgets/hk_chip.dart';

const _filterLabels = {
  LedgerFilter.all: 'All',
  LedgerFilter.youllGet: "You'll Get",
  LedgerFilter.youllGive: "You'll Give",
  LedgerFilter.settled: 'Settled',
};

const _sortLabels = {
  LedgerSort.recent: 'Most recent',
  LedgerSort.highest: 'Highest amount',
  LedgerSort.least: 'Least amount',
  LedgerSort.name: 'Name',
  LedgerSort.oldest: 'Oldest',
};

const _sortButtonWidth = 48.0;

/// One-line search, filter chips and sort. The search field is compact until
/// focused, then takes the chips' space so there is room to type.
class HomeFilterBar extends StatefulWidget {
  const HomeFilterBar({
    super.key,
    required this.searchController,
    required this.onSearchChanged,
    required this.filter,
    required this.onFilterChanged,
    required this.sort,
    required this.onSortChanged,
    required this.societies,
    required this.selectedSocietyId,
    required this.onSocietyChanged,
  });

  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final LedgerFilter filter;
  final ValueChanged<LedgerFilter> onFilterChanged;
  final LedgerSort sort;
  final ValueChanged<LedgerSort> onSortChanged;
  final List<Society> societies;
  final String? selectedSocietyId;

  /// Null when the society is fixed (staff).
  final ValueChanged<String?>? onSocietyChanged;

  @override
  State<HomeFilterBar> createState() => _HomeFilterBarState();
}

class _HomeFilterBarState extends State<HomeFilterBar> {
  final _searchFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSearching = _searchFocus.hasFocus;
    // Icon and padding, plus room for "Search…" at the user's text size.
    final compactWidth = 48 + MediaQuery.textScalerOf(context).scale(60);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: const BoxDecoration(
        color: AppColors.cardBackground,
        border: Border(bottom: BorderSide(color: AppColors.borderColor)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            SizedBox(
              width: isSearching
                  ? constraints.maxWidth - _sortButtonWidth
                  : compactWidth,
              child: _SearchField(
                controller: widget.searchController,
                focusNode: _searchFocus,
                onChanged: widget.onSearchChanged,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(spacing: 6, children: _chips()),
              ),
            ),
            _SortButton(sort: widget.sort, onChanged: widget.onSortChanged),
          ],
        ),
      ),
    );
  }

  List<Widget> _chips() => [
    for (final MapEntry(key: filter, value: label) in _filterLabels.entries)
      HKChip(
        label: label,
        active: widget.filter == filter,
        onTap: () => widget.onFilterChanged(filter),
      ),
    if (widget.societies.isNotEmpty)
      _SocietyChip(
        societies: widget.societies,
        selectedId: widget.selectedSocietyId,
        onChanged: widget.onSocietyChanged,
      ),
  ];
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  OutlineInputBorder _border(BorderSide side) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: side,
  );

  @override
  Widget build(BuildContext context) {
    final hasQuery = controller.text.isNotEmpty;
    const activeSide = BorderSide(color: AppColors.primary, width: 1.5);
    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      onTapOutside: (_) => focusNode.unfocus(),
      textInputAction: TextInputAction.search,
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(
        hintText: focusNode.hasFocus ? 'Search name, flat, phone…' : 'Search…',
        hintStyle: const TextStyle(color: AppColors.textSub, fontSize: 14),
        hintMaxLines: 1,
        prefixIcon: const Icon(Icons.search, size: 20),
        prefixIconConstraints: const BoxConstraints(minWidth: 36),
        suffixIcon: focusNode.hasFocus && hasQuery
            ? IconButton(
                icon: const Icon(Icons.close, size: 18),
                tooltip: 'Clear search',
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              )
            : null,
        filled: true,
        fillColor: AppColors.scaffoldBackground,
        isDense: true,
        constraints: const BoxConstraints(minHeight: 48),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        // A blue outline shows a search is still narrowing the list.
        enabledBorder: _border(hasQuery ? activeSide : BorderSide.none),
        focusedBorder: _border(activeSide),
      ),
    );
  }
}

class _SocietyChip extends StatelessWidget {
  const _SocietyChip({
    required this.societies,
    required this.selectedId,
    required this.onChanged,
  });

  // PopupMenuButton treats null as "dismissed", so "All" needs its own value.
  static const _all = '';

  final List<Society> societies;
  final String? selectedId;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = societies.where((s) => s.id == selectedId).firstOrNull;
    final onChanged = this.onChanged;
    if (onChanged == null) {
      return HKChip(label: selected?.name ?? 'Society', active: true);
    }
    return PopupMenuButton<String>(
      tooltip: 'Filter by society',
      position: PopupMenuPosition.under,
      color: AppColors.cardBackground,
      initialValue: selectedId ?? _all,
      onSelected: (id) => onChanged(id == _all ? null : id),
      itemBuilder: (_) => [
        const PopupMenuItem(value: _all, child: Text('All Societies')),
        for (final society in societies)
          PopupMenuItem(value: society.id, child: Text(society.name)),
      ],
      child: HKChip(
        label: selected?.name ?? 'All Societies',
        active: selected != null,
        trailingIcon: Icons.arrow_drop_down,
      ),
    );
  }
}

class _SortButton extends StatelessWidget {
  const _SortButton({required this.sort, required this.onChanged});

  final LedgerSort sort;
  final ValueChanged<LedgerSort> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _sortButtonWidth,
      child: PopupMenuButton<LedgerSort>(
        icon: const Icon(Icons.sort),
        tooltip: 'Sort by ${_sortLabels[sort]}',
        initialValue: sort,
        onSelected: onChanged,
        itemBuilder: (_) => [
          for (final MapEntry(key: option, value: label) in _sortLabels.entries)
            CheckedPopupMenuItem(
              value: option,
              checked: sort == option,
              child: Text(label),
            ),
        ],
      ),
    );
  }
}
