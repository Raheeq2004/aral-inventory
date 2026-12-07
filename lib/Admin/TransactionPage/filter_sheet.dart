import 'package:aral_project/Admin/providers/filter_provider.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

// ---------------------------------------------------------------------------
// The choices of each filter. They are EXACTLY the strings the repository
// already understands (for example 'IN • received'), so do not reword them.
// ---------------------------------------------------------------------------
const List<String> _datePresets = [
  'Today',
  'Yesterday',
  'Last 7 days',
  'This month',
];
const List<String> _movementOptions = ['IN • received', 'OUT • issued'];
// The warehouses of the company. Add a new name here if one is built.
const List<String> _knownWarehouses = ['WH1', 'WH2'];
const List<double> _lengthPresets = [6.3, 5.7, 6.0, 6.8, 5.8, 5.0];
const List<String> _sortOptions = [
  'Newest first',
  'Oldest first',
  'Largest quantity',
];

/// The filter sheet (design F2): a SHORT list with one row per filter.
///
///   [icon]  Date        Last 7 days  >
///   [icon]  Movement    Any          >
///   ...
///           [ Show 12 results ]
///
/// Tapping a row opens a small picker with only THAT filter's options.
/// Compared with the old sheet (5 sections of big boxes, scrolling):
///  * it fits on one screen and needs no scrolling;
///  * the chosen value is written on the row, in green;
///  * a filter is applied the moment you pick it, so the list behind the
///    sheet changes live and the button shows the real result count
///    ("Show 12 results"). The old "Apply Filters" button is not needed.
///  * the warehouse list is WH1 + WH2 plus any other warehouse found in the
///    real transactions; the made-up rack counts are gone.
///  * no raw colours: everything comes from AppTheme.
class FilterBottonSheetContent extends StatelessWidget {
  const FilterBottonSheetContent({super.key});

  @override
  Widget build(BuildContext context) {
    // `context.watch` = "rebuild me when this object changes", so the row
    // values update right after the picker closes.
    final f = context.watch<TransactionFilterProvider>();
    // How many transactions match RIGHT NOW (filters + search).
    final int count = context.watch<TransactionData>().transactions.length;

    // The text shown on the right of each row. `??` = "if the left side is
    // null, use the right side".
    final String lengthText = f.isCustomLength
        ? (f.selectedLength != null ? '${f.selectedLength} m' : 'Custom')
        : (f.selectedLength != null ? '${f.selectedLength} m' : 'Any');

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusLg),
        ),
      ),
      // SafeArea keeps the button above the phone's gesture bar.
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                height: 4,
                width: 40,
                margin: const EdgeInsets.only(
                  top: AppTheme.spaceMd,
                  bottom: AppTheme.spaceSm,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.greyColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header: title + Reset
              Padding(
                padding: const EdgeInsets.only(
                  left: AppTheme.spaceXl - AppTheme.spaceXs,
                  right: AppTheme.spaceSm,
                ),
                child: Row(
                  children: [
                    Text(
                      'Filters',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        f.resetAll();
                        _apply(context);
                      },
                      child: const Text('Reset'),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // The five filter rows
              _FilterRow(
                icon: Icons.calendar_today_outlined,
                label: 'Date',
                value: f.selectedDate ?? 'Any',
                isSet: f.selectedDate != null,
                onTap: () => _pickDate(context),
              ),
              _FilterRow(
                icon: Icons.swap_vert_rounded,
                label: 'Movement',
                value: f.selectedMovement ?? 'Any',
                isSet: f.selectedMovement != null,
                onTap: () => _pickMovement(context),
              ),
              _FilterRow(
                icon: Icons.warehouse_outlined,
                label: 'Warehouse',
                value: f.selectedWarehouse ?? 'Any',
                isSet: f.selectedWarehouse != null,
                onTap: () => _pickWarehouse(context),
              ),
              _FilterRow(
                icon: Icons.straighten,
                label: 'Length',
                value: lengthText,
                isSet: f.selectedLength != null,
                onTap: () => _pickLength(context),
              ),
              _FilterRow(
                icon: Icons.sort_rounded,
                label: 'Sort by',
                value: f.selectedSort ?? 'Default',
                isSet: f.selectedSort != null,
                onTap: () => _pickSort(context),
                isLast: true,
              ),

              // The button: closes the sheet and tells the real count.
              Padding(
                padding: const EdgeInsets.all(AppTheme.spaceLg),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      count == 1 ? 'Show 1 result' : 'Show $count results',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // APPLY: send the chosen filters to the repository. Called after EVERY
  // change, so the list behind the sheet is always up to date.
  // -------------------------------------------------------------------------
  static void _apply(BuildContext context) {
    final f = context.read<TransactionFilterProvider>();
    context.read<TransactionData>().setFilters(
      date: f.selectedDate,
      customDateRange: f.customDateRange,
      movement: f.selectedMovement,
      warehouse: f.selectedWarehouse,
      length: f.selectedLength,
      sort: f.selectedSort,
    );
  }

  // -------------------------------------------------------------------------
  // PICKERS. Each one opens a small sheet with that filter's options only.
  // `context.read` (not watch) because we only need the object once, when
  // the user taps; we do not want to rebuild on every change here.
  // -------------------------------------------------------------------------
  Future<void> _pickDate(BuildContext context) {
    final f = context.read<TransactionFilterProvider>();
    // A custom range is stored as text like "1 Dec - 5 Dec". It is "custom"
    // when the date is set but is not one of the four presets.
    final bool isCustom =
        f.selectedDate != null && !_datePresets.contains(f.selectedDate);

    return _openPicker(
      context,
      title: 'Date',
      builder: (pickerContext) => [
        _OptionTile(
          label: 'Any',
          selected: f.selectedDate == null,
          onTap: () {
            if (f.selectedDate != null) f.setDate(null);
            _apply(context);
            Navigator.pop(pickerContext);
          },
        ),
        for (final preset in _datePresets)
          _OptionTile(
            label: preset,
            selected: f.selectedDate == preset,
            onTap: () {
              // Leaving a custom range: clear it first, so the old range
              // cannot stay behind the new preset.
              if (f.customDateRange != null) f.setDate(null);
              if (f.selectedDate != preset) f.setDate(preset);
              _apply(context);
              Navigator.pop(pickerContext);
            },
          ),
        _OptionTile(
          label: isCustom ? 'Custom: ${f.selectedDate}' : 'Custom range…',
          selected: isCustom,
          onTap: () async {
            Navigator.pop(pickerContext);
            // Flutter's own date-range picker (it already uses the app
            // theme, so no colour settings are needed).
            final DateTimeRange? picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
            );
            // After an `await` the screen may be gone; check `mounted`.
            if (picked != null && context.mounted) {
              f.setCustomDateRange(picked);
              _apply(context);
            }
          },
        ),
      ],
    );
  }

  Future<void> _pickMovement(BuildContext context) {
    final f = context.read<TransactionFilterProvider>();
    return _openPicker(
      context,
      title: 'Movement',
      builder: (pickerContext) => [
        _OptionTile(
          label: 'Any',
          selected: f.selectedMovement == null,
          onTap: () {
            if (f.selectedMovement != null) f.setMovement(null);
            _apply(context);
            Navigator.pop(pickerContext);
          },
        ),
        for (final option in _movementOptions)
          _OptionTile(
            label: option,
            selected: f.selectedMovement == option,
            onTap: () {
              if (f.selectedMovement != option) f.setMovement(option);
              _apply(context);
              Navigator.pop(pickerContext);
            },
          ),
      ],
    );
  }

  Future<void> _pickWarehouse(BuildContext context) {
    final f = context.read<TransactionFilterProvider>();

    // The warehouse is the first part of the location code
    // ("WH1-A3-03" -> "WH1"). We start from the two known warehouses, so
    // WH2 is ALWAYS in the list (even before it has any transaction), and
    // add any other warehouse found in the real transactions, so a third
    // one appears by itself. `{...}` builds a Set (a list with no
    // duplicates); `..sort()` sorts it after it is turned into a list.
    final List<String> warehouses =
        {
          ..._knownWarehouses,
          for (final tx
              in context.read<TransactionData>().transactionDataList)
            if (tx.locationCode.contains('-')) tx.locationCode.split('-').first,
        }.toList()..sort();

    return _openPicker(
      context,
      title: 'Warehouse',
      builder: (pickerContext) => [
        _OptionTile(
          label: 'Any',
          selected: f.selectedWarehouse == null,
          onTap: () {
            if (f.selectedWarehouse != null) f.setWarehouse(null);
            _apply(context);
            Navigator.pop(pickerContext);
          },
        ),
        for (final wh in warehouses)
          _OptionTile(
            label: wh,
            selected: f.selectedWarehouse == wh,
            onTap: () {
              if (f.selectedWarehouse != wh) f.setWarehouse(wh);
              _apply(context);
              Navigator.pop(pickerContext);
            },
          ),
      ],
    );
  }

  Future<void> _pickSort(BuildContext context) {
    final f = context.read<TransactionFilterProvider>();
    return _openPicker(
      context,
      title: 'Sort by',
      builder: (pickerContext) => [
        _OptionTile(
          label: 'Default',
          selected: f.selectedSort == null,
          onTap: () {
            if (f.selectedSort != null) f.setSort(null);
            _apply(context);
            Navigator.pop(pickerContext);
          },
        ),
        for (final option in _sortOptions)
          _OptionTile(
            label: option,
            selected: f.selectedSort == option,
            onTap: () {
              if (f.selectedSort != option) f.setSort(option);
              _apply(context);
              Navigator.pop(pickerContext);
            },
          ),
      ],
    );
  }

  /// Length has a text field (custom length), so it has its own widget.
  Future<void> _pickLength(BuildContext context) {
    return _openPicker(
      context,
      title: 'Length',
      builder: (pickerContext) => [
        _LengthPicker(onChanged: () => _apply(context)),
      ],
    );
  }

  /// Opens the small picker sheet. Its look (white, rounded top) comes from
  /// `bottomSheetTheme` in theme.dart. `isScrollControlled: true` lets the
  /// sheet rise above the keyboard for the custom-length field.
  static Future<void> _openPicker(
    BuildContext context, {
    required String title,
    required List<Widget> Function(BuildContext pickerContext) builder,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (pickerContext) => SafeArea(
        child: Padding(
          // `viewInsetsOf(...).bottom` = the keyboard height.
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(pickerContext).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.spaceXl - AppTheme.spaceXs,
                    AppTheme.spaceLg,
                    AppTheme.spaceXl - AppTheme.spaceXs,
                    AppTheme.spaceSm,
                  ),
                  child: Text(
                    title,
                    style: Theme.of(pickerContext).textTheme.titleLarge,
                  ),
                ),
                ...builder(pickerContext),
                const SizedBox(height: AppTheme.spaceSm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One row of the main sheet: round icon, label, value (green when a
/// filter is set), arrow.
class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.isSet,
    required this.onTap,
    this.isLast = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isSet; // true = a filter is on -> value is drawn green
  final VoidCallback onTap;
  final bool isLast; // the last row has no line under it

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spaceXl - AppTheme.spaceXs,
          ),
          leading: Container(
            width: AppTheme.iconLg + AppTheme.spaceMd,
            height: AppTheme.iconLg + AppTheme.spaceMd,
            decoration: const BoxDecoration(
              color: AppTheme.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: AppTheme.iconMd, color: AppTheme.primaryColor),
          ),
          title: Text(label, style: theme.textTheme.bodyLarge),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // `Flexible` + ellipsis: a long value ("1 Dec - 5 Dec") can
              // never push the arrow off the screen.
              Flexible(
                child: Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isSet
                        ? AppTheme.primaryColor
                        : AppTheme.textColorSecondary,
                    fontWeight: isSet ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(width: AppTheme.spaceXs),
              const Icon(
                Icons.chevron_right,
                color: AppTheme.textColorSecondary,
              ),
            ],
          ),
        ),
        if (!isLast) const Divider(height: 1),
      ],
    );
  }
}

/// One option in a picker: the word, and a green check when it is chosen.
class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceXl - AppTheme.spaceXs,
      ),
      title: Text(
        label,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      trailing: selected
          ? const Icon(Icons.check_rounded, color: AppTheme.primaryColor)
          : null,
    );
  }
}

/// The Length picker: preset chips + a "Custom" chip that shows a number
/// field. It is a StatefulWidget because it owns a TextEditingController
/// (the object that holds what the user typed).
class _LengthPicker extends StatefulWidget {
  const _LengthPicker({required this.onChanged});

  /// Called after every change, so the sheet can re-apply the filters.
  final VoidCallback onChanged;

  @override
  State<_LengthPicker> createState() => _LengthPickerState();
}

class _LengthPickerState extends State<_LengthPicker> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final f = context.read<TransactionFilterProvider>();
    // Show the earlier custom value again when the picker is reopened.
    _controller = TextEditingController(
      text: f.isCustomLength && f.selectedLength != null
          ? f.selectedLength.toString()
          : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose(); // free the controller's memory
    super.dispose();
  }

  /// Turn the "custom" mode off and clear the length (used by "Any" and by
  /// the preset chips). The provider's own methods toggle, so we only call
  /// them when there is something to switch off.
  void _clearLength(TransactionFilterProvider f) {
    if (f.isCustomLength) {
      f.selectCustomLength();
    } else if (f.selectedLength != null) {
      f.setLength(f.selectedLength);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = context.watch<TransactionFilterProvider>();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.spaceXl - AppTheme.spaceXs,
        0,
        AppTheme.spaceXl - AppTheme.spaceXs,
        AppTheme.spaceLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // `Wrap` = chips that continue on the next line when full.
          Wrap(
            spacing: AppTheme.spaceSm,
            runSpacing: AppTheme.spaceSm,
            children: [
              ChoiceChip(
                label: const Text('Any'),
                selected: !f.isCustomLength && f.selectedLength == null,
                onSelected: (_) {
                  _clearLength(f);
                  _controller.clear();
                  widget.onChanged();
                  Navigator.pop(context);
                },
              ),
              for (final len in _lengthPresets)
                ChoiceChip(
                  label: Text('$len'),
                  selected: !f.isCustomLength && f.selectedLength == len,
                  onSelected: (_) {
                    if (f.isCustomLength) f.selectCustomLength();
                    if (f.selectedLength != len) f.setLength(len);
                    _controller.clear();
                    widget.onChanged();
                    Navigator.pop(context);
                  },
                ),
              ChoiceChip(
                label: const Text('Custom'),
                selected: f.isCustomLength,
                onSelected: (_) {
                  _controller.clear();
                  f.selectCustomLength();
                  widget.onChanged();
                },
              ),
            ],
          ),
          if (f.isCustomLength) ...[
            const SizedBox(height: AppTheme.spaceMd),
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                // Only digits and one decimal point (for example 6.5).
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
              onChanged: (value) {
                f.setLength(double.tryParse(value.trim()), isCustom: true);
                widget.onChanged();
              },
              decoration: const InputDecoration(
                labelText: 'Custom length',
                hintText: 'e.g. 6.5',
                suffixText: 'm',
              ),
            ),
          ],
        ],
      ),
    );
  }
}