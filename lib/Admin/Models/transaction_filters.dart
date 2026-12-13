import 'package:aral_project/Admin/ReportsPage/report_filters.dart';
import 'package:flutter/material.dart';

/// How the Transactions list is sorted (fix 3.3: an enum, not text, so a
/// typo can't silently break the sort, and a missing case is a compile
/// error).
enum TransactionSort {
  newest('Newest first'),
  oldest('Oldest first'),
  largestQuantity('Largest quantity');

  const TransactionSort(this.label);

  /// The words on the chip.
  final String label;
}

/// Every filter of the Transactions list, in ONE small object (fix 3.2).
///
/// The date uses the same [ReportPeriod] enum as the Reports page, so both
/// pages mean exactly the same thing by "Last 7 days" (fix 3.3).
///
/// `@immutable` = a value never changes after it is made; to change one
/// filter you make a new object with [copyWith].
@immutable
class TransactionFilters {
  const TransactionFilters({
    this.date,
    this.customRange,
    this.movement,
    this.warehouse,
    this.length,
    this.sort,
  });

  /// No filters at all.
  static const none = TransactionFilters();

  /// today / yesterday / last7Days / thisMonth / custom (then see
  /// [customRange]).
  final ReportPeriod? date;

  /// The picked dates when [date] is [ReportPeriod.custom].
  final DateTimeRange? customRange;

  /// 'IN • received' or 'OUT • issued'. (Becomes the Direction enum in 3.4.)
  final String? movement;

  /// 'WH1' or 'WH2'.
  final String? warehouse;

  /// Item length in metres.
  final double? length;

  final TransactionSort? sort;

  /// The words for the date chip: "Today", or "3–15 Nov" for a range.
  String? get dateLabel {
    final d = date;
    if (d == null) return null;
    if (d == ReportPeriod.custom) {
      final r = customRange;
      return r == null ? kPeriodLabels[d] : formatRange(r);
    }
    return kPeriodLabels[d];
  }

  /// How many filters are on (the number on the filter button).
  int get activeCount =>
      [date, movement, warehouse, length, sort].where((v) => v != null).length;

  bool get isEmpty => activeCount == 0;

  /// A copy with some values changed.
  ///
  /// Each argument is a small function that RETURNS the new value, so a
  /// filter can also be set back to null:
  ///   copyWith(sort: () => TransactionSort.newest)   // set
  ///   copyWith(sort: () => null)               // clear
  ///   copyWith()                               // keep everything
  TransactionFilters copyWith({
    ReportPeriod? Function()? date,
    DateTimeRange? Function()? customRange,
    String? Function()? movement,
    String? Function()? warehouse,
    double? Function()? length,
    TransactionSort? Function()? sort,
  }) {
    return TransactionFilters(
      date: date != null ? date() : this.date,
      customRange: customRange != null ? customRange() : this.customRange,
      movement: movement != null ? movement() : this.movement,
      warehouse: warehouse != null ? warehouse() : this.warehouse,
      length: length != null ? length() : this.length,
      sort: sort != null ? sort() : this.sort,
    );
  }
}
