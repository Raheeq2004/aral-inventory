import 'package:aral_project/Admin/Models/transaction_filters.dart';
import 'package:aral_project/Admin/ReportsPage/report_filters.dart';
import 'package:aral_project/Admin/providers/filter_provider.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class FilterBottonSheetContent extends StatefulWidget {
  const FilterBottonSheetContent({super.key});

  @override
  State<FilterBottonSheetContent> createState() =>
      _FilterBottonSheetContentState();
}

class _FilterBottonSheetContentState extends State<FilterBottonSheetContent> {
  late final TextEditingController _customLengthController;

  @override
  void initState() {
    super.initState();
    final filterProvider = context.read<TransactionFilterProvider>();
    // Pre-fill the input if a custom length was already applied earlier
    _customLengthController = TextEditingController(
      text:
          filterProvider.isCustomLength && filterProvider.selectedLength != null
          ? filterProvider.selectedLength.toString()
          : '',
    );
  }

  @override
  void dispose() {
    _customLengthController.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // build() only ASSEMBLES the sheet. Every part of the sheet is a small
  // method below (one method = one section), so each part can be read,
  // tested and changed on its own. The screen looks exactly as before.
  // ------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    // Watch the provider so the bottom sheet updates instantly
    final filterProvider = context.watch<TransactionFilterProvider>();

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusLg),
        ),
      ),
      padding: EdgeInsets.only(
        top: 12,
        left: 20,
        right: 20,
        // lift the sheet above the keyboard
        bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDragHandle(),
              _buildHeader(filterProvider),
              const Divider(height: 24, color: AppTheme.borderColor),
              const SizedBox(height: 10),
              _buildDateSection(filterProvider),
              const SizedBox(height: 20),
              _buildMovementSection(filterProvider),
              const SizedBox(height: 20),
              _buildLengthSection(filterProvider),
              const SizedBox(height: 20),
              _buildWarehouseSection(filterProvider),
              const SizedBox(height: 20),
              _buildSortSection(filterProvider),
              const SizedBox(height: 24),
              _buildApplyButton(filterProvider),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────────────────────── the sections ─────────────────────────────

  /// The small grey pill at the top (centered).
  Widget _buildDragHandle() {
    return Center(
      child: Container(
        height: 4,
        width: 40,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: AppTheme.borderColor,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  /// "Filters" + the Active (n) badge + Reset all + close.
  Widget _buildHeader(TransactionFilterProvider filterProvider) {
    return Row(
      children: [
        const Text(
          'Filters',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: AppTheme.textColorPrimary,
          ),
        ),
        const SizedBox(width: 10),
        if (filterProvider.activeFiltersCount > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: const BoxDecoration(
              borderRadius: AppTheme.borderRadiusMd,
              color: AppTheme.primaryColor,
            ),
            child: Text(
              'Active (${filterProvider.activeFiltersCount})',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        const Spacer(),
        TextButton(
          onPressed: () => {
            // the typed length must be cleared too, not only the provider
            _customLengthController.clear(),
            filterProvider.resetAll(),
          },
          child: const Text(
            'Reset all',
            style: TextStyle(
              color: AppTheme.secondaryColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close, color: AppTheme.textColorSecondary),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }

  /// Date: the quick periods + "Custom range...".
  Widget _buildDateSection(TransactionFilterProvider filterProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Date',
          value: filterProvider.selectedDate ?? 'Select Date',
          isActive: filterProvider.selectedDate != null,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in const [
              ReportPeriod.today,
              ReportPeriod.yesterday,
              ReportPeriod.last7Days,
              ReportPeriod.thisMonth,
            ])
              _buildCustomChoiceChip(
                kPeriodLabels[p]!,
                filterProvider.selectedPeriod == p,
                (val) => filterProvider.setDate(p),
              ),
            _buildCustomChoiceChip(
              'Custom range...',
              filterProvider.selectedPeriod == ReportPeriod.custom,
              (val) => _pickCustomRange(filterProvider),
            ),
          ],
        ),
      ],
    );
  }

  /// Opens Flutter's date-range picker and gives the result to the provider.
  Future<void> _pickCustomRange(TransactionFilterProvider filterProvider) async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      currentDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.primaryColor,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      filterProvider.setCustomDateRange(picked);
    }
  }

  /// Movement: IN / OUT.
  Widget _buildMovementSection(TransactionFilterProvider filterProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Movement',
          value: filterProvider.selectedMovement ?? 'Select Movement',
          isActive: filterProvider.selectedMovement != null,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildCustomChoiceChip(
              'IN • received',
              filterProvider.selectedMovement == 'IN • received',
              (val) => filterProvider.setMovement('IN • received'),
            ),
            _buildCustomChoiceChip(
              'OUT • issued',
              filterProvider.selectedMovement == 'OUT • issued',
              (val) => filterProvider.setMovement('OUT • issued'),
            ),
          ],
        ),
      ],
    );
  }

  /// Length: the frequent lengths + "Custom" (which shows a text field).
  Widget _buildLengthSection(TransactionFilterProvider filterProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Length',
          value: filterProvider.selectedLength != null
              ? '${filterProvider.selectedLength} Selected'
              : 'Select Length',
          isActive: filterProvider.selectedLength != null,
        ),
        const SizedBox(height: 12),
        // Frequently used length chips based on your dataset
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var len in [6.3, 5.7, 6.0, 6.8, 5.8, 5.0])
              _buildCustomChoiceChip(
                '$len',
                filterProvider.selectedLength == len,
                (val) => filterProvider.setLength(len),
              ),
            _buildCustomChoiceChip(
              'Custom',
              filterProvider.isCustomLength,
              (val) {
                _customLengthController.clear();
                filterProvider.selectCustomLength();
              },
            ),
          ],
        ),
        // Custom Length TextField shown when the "Custom" chip is active
        if (filterProvider.isCustomLength) ...[
          const SizedBox(height: 14),
          _buildCustomLengthField(filterProvider),
        ],
      ],
    );
  }

  /// The text field for a length that is not in the chips (e.g. 6.5).
  Widget _buildCustomLengthField(TransactionFilterProvider filterProvider) {
    return TextField(
      controller: _customLengthController,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        // Allows numbers with optional decimal point (e.g., 6.5)
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
      ],
      onChanged: (value) {
        final parsed = double.tryParse(value.trim());
        filterProvider.setLength(parsed, isCustom: true);
      },
      decoration: const InputDecoration(
        labelText: 'Custom length',
        labelStyle: TextStyle(
          color: AppTheme.secondaryColor,
          fontWeight: FontWeight.w500,
        ),
        hintText: 'e.g. 6.5',
        suffixText: 'm',
        suffixStyle: TextStyle(
          color: AppTheme.textColorSecondary,
          fontSize: 16,
        ),
        filled: true,
        fillColor: AppTheme.surfaceColor,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppTheme.borderRadiusMd,
          borderSide: BorderSide(color: AppTheme.secondaryColor, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppTheme.borderRadiusMd,
          borderSide: BorderSide(color: AppTheme.secondaryColor, width: 2),
        ),
      ),
    );
  }

  /// Warehouse & location: the two warehouse cards.
  Widget _buildWarehouseSection(TransactionFilterProvider filterProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Warehouse & location',
          value: filterProvider.selectedWarehouse != null
              ? '${filterProvider.selectedWarehouse} Selected'
              : 'Select Location',
          isActive: filterProvider.selectedWarehouse != null,
        ),
        const SizedBox(height: 4),
        const Text(
          'Location code = Warehouse – Rack – Shelf (e.g. WH1-B3-02)',
          style: TextStyle(fontSize: 12, color: AppTheme.textColorSecondary),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _WarehouseCard(
                name: 'WH1',
                details: '30 racks • 571 shelves',
                isSelected: filterProvider.selectedWarehouse == 'WH1',
                onTap: () => filterProvider.setWarehouse('WH1'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _WarehouseCard(
                name: 'WH2',
                details: '21 racks • 360 shelves',
                isSelected: filterProvider.selectedWarehouse == 'WH2',
                onTap: () => filterProvider.setWarehouse('WH2'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Sort by: one chip per [TransactionSort] value.
  Widget _buildSortSection(TransactionFilterProvider filterProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Sort by',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: AppTheme.textColorPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in TransactionSort.values)
              _buildCustomChoiceChip(
                s.label,
                filterProvider.selectedSortOrder == s,
                (val) => filterProvider.setSort(s),
              ),
          ],
        ),
      ],
    );
  }

  /// "Apply Filters": gives the chosen filters to the list and closes.
  Widget _buildApplyButton(TransactionFilterProvider filterProvider) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () {
          Provider.of<TransactionData>(
            context,
            listen: false,
          ).setFilters(filterProvider.filters);
          Navigator.pop(context);
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryColor,
          padding: const EdgeInsets.symmetric(vertical: 16),
          elevation: 0,
        ),
        child: const Text(
          'Apply Filters',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildCustomChoiceChip(
    String label,
    bool isSelected,
    Function(bool) onSelected,
  ) {
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: onSelected,
      // AURORA colours: the chosen chip is MINT with a green outline
      // (the old file used a peach colour from the previous theme).
      selectedColor: AppTheme.secondaryContainer,
      backgroundColor: AppTheme.surfaceColor,
      labelStyle: TextStyle(
        color: isSelected
            ? AppTheme.onSecondaryContainer
            : AppTheme.textColorSecondary,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: AppTheme.borderRadiusSm,
        side: BorderSide(
          color: isSelected ? AppTheme.primaryColor : AppTheme.outlineColor,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      showCheckmark: isSelected,
      checkmarkColor: AppTheme.primaryColor,
    );
  }
}

// ───────────────────────── small reusable pieces ─────────────────────────

/// The title of a section on the left and, on the right, what is chosen now
/// ("Select Date" in grey, or the value in green when something is chosen).
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.value,
    required this.isActive,
  });

  final String title;
  final String value;
  final bool isActive; // true → the value is shown in green

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: AppTheme.textColorPrimary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            color: isActive
                ? AppTheme.secondaryColor
                : AppTheme.textColorSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// One warehouse card (WH1 / WH2). Before, the same 50 lines were written
/// twice; now one widget is used for both.
class _WarehouseCard extends StatelessWidget {
  const _WarehouseCard({
    required this.name,
    required this.details,
    required this.isSelected,
    required this.onTap,
  });

  final String name; // 'WH1'
  final String details; // '30 racks • 571 shelves'
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.secondaryContainer
              : AppTheme.surfaceColor,
          borderRadius: AppTheme.borderRadiusMd,
          border: Border.all(
            color: isSelected ? AppTheme.primaryColor : AppTheme.borderColor,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  Icons.home,
                  size: 20,
                  color: isSelected
                      ? AppTheme.primaryColor
                      : AppTheme.textColorSecondary,
                ),
                if (isSelected)
                  const Icon(
                    Icons.check_circle,
                    size: 18,
                    color: AppTheme.primaryColor,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              name,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppTheme.textColorPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              details,
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.textColorSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}