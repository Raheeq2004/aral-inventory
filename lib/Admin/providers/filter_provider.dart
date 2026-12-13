import 'package:aral_project/Admin/Models/transaction_filters.dart';
import 'package:aral_project/Admin/ReportsPage/report_filters.dart';
import 'package:flutter/material.dart';

/// What the filter sheet and the chips SHOW (the "draft").
/// "Apply" hands [filters] to TransactionData in one go.
class TransactionFilterProvider extends ChangeNotifier {
  TransactionFilters _filters = TransactionFilters.none;

  /// Only for the sheet: is the "Custom" length chip open? (Not a filter
  /// itself: the length it leads to is stored in [filters].)
  bool _isCustomLength = false;

  /// All the filters as one object (hand this to TransactionData).
  TransactionFilters get filters => _filters;

  // ---------------- what is selected ----------------

  /// The chosen period (null = any date). Compare with ReportPeriod.today…
  ReportPeriod? get selectedPeriod => _filters.date;

  /// The chosen sort (null = default order).
  TransactionSort? get selectedSortOrder => _filters.sort;
  // Words for the chips and the sheet headers (unchanged names).
  String? get selectedDate => _filters.dateLabel;
  String? get selectedSort => _filters.sort?.label;

  DateTimeRange? get customDateRange => _filters.customRange;
  String? get selectedMovement => _filters.movement;
  String? get selectedWarehouse => _filters.warehouse;
  double? get selectedLength => _filters.length;
  bool get isCustomLength => _isCustomLength;

  int get activeFiltersCount => _filters.activeCount;
  bool get hasActiveFilters => !_filters.isEmpty;

  // ---------------- setters ----------------
  // Tapping the chip that is already selected turns it off (null).

  /// Preset chips and the custom text field.
  void setLength(double? length, {bool isCustom = false}) {
    if (isCustom) {
      _isCustomLength = true;
      _filters = _filters.copyWith(length: () => length);
    } else {
      _isCustomLength = false;
      _filters = _filters.copyWith(
        length: () => _filters.length == length ? null : length,
      );
    }
    notifyListeners();
  }

  /// Opens / closes the "Custom" length chip.
  void selectCustomLength() {
    _isCustomLength = !_isCustomLength;
    _filters = _filters.copyWith(length: () => null);
    notifyListeners();
  }

  /// A preset period (Today, Yesterday, …) or null to clear the date.
  void setDate(ReportPeriod? period) {
    final next = _filters.date == period ? null : period;
    _filters = _filters.copyWith(
      date: () => next,
      // a preset or "off" never keeps the old custom range
      customRange: () => null,
    );
    notifyListeners();
  }

  void setCustomDateRange(DateTimeRange range) {
    _filters = _filters.copyWith(
      date: () => ReportPeriod.custom,
      customRange: () => range,
    );
    notifyListeners();
  }

  void setMovement(String? movement) {
    _filters = _filters.copyWith(
      movement: () => _filters.movement == movement ? null : movement,
    );
    notifyListeners();
  }

  void setWarehouse(String? warehouse) {
    _filters = _filters.copyWith(
      warehouse: () => _filters.warehouse == warehouse ? null : warehouse,
    );
    notifyListeners();
  }

  void setSort(TransactionSort? sort) {
    _filters = _filters.copyWith(
      sort: () => _filters.sort == sort ? null : sort,
    );
    notifyListeners();
  }

  void resetAll() {
    _filters = TransactionFilters.none;
    _isCustomLength = false;
    notifyListeners();
  }
}
