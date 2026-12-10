import 'package:flutter/material.dart';

/// Every filter of the Transactions list, in ONE small object.
///
/// Before, the same six values were stored twice (in
/// TransactionFilterProvider AND in TransactionData) and copied field by
/// field in three places. Now both keep one `TransactionFilters`, and
/// "apply" just hands the whole object over.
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

  /// 'Today', 'Yesterday', 'Last 7 days', 'This month', or the label of a
  /// custom range ("1 Nov - 9 Nov").
  final String? date;

  /// The picked dates when [date] is a custom range.
  final DateTimeRange? customRange;

  /// 'IN • received' or 'OUT • issued'.
  final String? movement;

  /// 'WH1' or 'WH2'.
  final String? warehouse;

  /// Item length in metres.
  final double? length;

  /// 'Newest first', 'Oldest first' or 'Largest quantity'.
  final String? sort;

  /// How many filters are on (the number on the filter button).
  int get activeCount =>
      [date, movement, warehouse, length, sort].where((v) => v != null).length;

  bool get isEmpty => activeCount == 0;

  /// A copy with some values changed.
  ///
  /// Each argument is a small function that RETURNS the new value, so a
  /// filter can also be set back to null:
  ///   copyWith(sort: () => 'Newest first')   // set
  ///   copyWith(sort: () => null)             // clear
  ///   copyWith()                             // keep everything
  TransactionFilters copyWith({
    String? Function()? date,
    DateTimeRange? Function()? customRange,
    String? Function()? movement,
    String? Function()? warehouse,
    double? Function()? length,
    String? Function()? sort,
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
