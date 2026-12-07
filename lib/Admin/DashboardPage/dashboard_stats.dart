// =====================================================================
// ARAL Inventory – Dashboard numbers (pure logic, no widgets)
// =====================================================================
//
// WHY a separate file?
//   The page (admin_dashboard.dart) should only DRAW. Counting
//   transactions into "today / this week / this month" is logic, and logic
//   in its own file can be tested without a phone
//   (see test/dashboard_stats_test.dart).
//
// WHAT it does:
//   Takes the list of transactions + the period the admin picked and
//   returns ONE DashSummary: the totals (in / out / net) and the bars of
//   the chart (one DashBucket per bar).
//
// THE COUNTING RULE (decision made with Raheeq):
//   A reversal and the original it cancels are NOT real stock movements.
//   Reversing "OUT 150" creates an "IN 150" that never arrived, so counting
//   it would show pieces in that never came. Both are skipped here.
//   (They still show in the Recent list, marked "Reversed" / "Reversal".)
// =====================================================================

import 'package:aral_project/Admin/Models/transactions_model.dart';

/// The three choices of the Today / Week / Month switch.
/// `enum` = a fixed list of allowed values: nobody can pass a wrong period.
enum DashPeriod { today, week, month }

/// ONE bar group of the chart: an IN bar and an OUT bar under one label.
class DashBucket {
  const DashBucket({
    required this.label,
    required this.inQty,
    required this.outQty,
  });

  /// Text under the bars: "Mon", "12", "Last wk" ...
  final String label;

  /// Total pieces that came IN / went OUT inside this bar group.
  final int inQty;
  final int outQty;

  bool get hasData => inQty > 0 || outQty > 0;

  // `==` and `hashCode` let Flutter ask "did the chart data really change?"
  // and skip repainting when it did not.
  @override
  bool operator ==(Object other) =>
      other is DashBucket &&
      other.label == label &&
      other.inQty == inQty &&
      other.outQty == outQty;

  @override
  int get hashCode => Object.hash(label, inQty, outQty);
}

/// Everything the dashboard needs for ONE period.
class DashSummary {
  const DashSummary({
    required this.period,
    required this.buckets,
    required this.inTotal,
    required this.outTotal,
    required this.highlight,
    required this.rangeLabel,
  });

  final DashPeriod period;
  final List<DashBucket> buckets;
  final int inTotal;
  final int outTotal;

  /// Which bar group gets the pale band + the bubble (the latest one that
  /// has data, or the last one if the whole period is empty).
  final int highlight;

  /// The small grey line under the switch: "Today · Sun 6 Dec".
  final String rangeLabel;

  /// Net change of stock = what came in minus what went out.
  int get net => inTotal - outTotal;

  /// True when nothing moved in this period (the page shows a quiet line).
  bool get isEmpty => inTotal == 0 && outTotal == 0;

  // ---- fixed texts (kept here so this file needs no `intl`) -----------
  static const List<String> _weekdays = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', //
  ];
  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// Today view: six bars of two hours, labelled by their start hour.
  /// Scans before 10:00 land in the first bar ("8") and scans from 18:00 on
  /// land in the last one ("18"), so no scan is ever dropped.
  static const List<String> _hourLabels = ['8', '10', '12', '14', '16', '18'];
  static const int _firstHour = 8; // the first bar starts at 08:00

  static const List<String> _monthLabels = [
    '3 wk ago', '2 wk ago', 'Last wk', 'This wk', //
  ];

  /// Date WITHOUT the clock, in UTC on purpose: subtracting two such dates
  /// always gives whole days (no daylight-saving surprises).
  static DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  /// Builds the summary.
  ///
  ///   [all]  every transaction we have loaded
  ///   [now]  only for tests; the app leaves it empty (= the real clock)
  factory DashSummary.build(
    List<TransactionModel> all,
    DashPeriod period, {
    DateTime? now,
  }) {
    final DateTime clock = (now ?? DateTime.now()).toLocal();
    final DateTime today = _day(clock);

    // 1) How many bars, and what are they called?
    final List<String> labels;
    final String range;
    switch (period) {
      case DashPeriod.today:
        labels = _hourLabels;
        range =
            'Today · ${_weekdays[today.weekday - 1]} ${today.day} '
            '${_months[today.month - 1]}';
      case DashPeriod.week:
        // Oldest day on the left, today on the right.
        labels = [
          for (int i = 6; i >= 0; i--)
            _weekdays[today.subtract(Duration(days: i)).weekday - 1],
        ];
        final DateTime first = today.subtract(const Duration(days: 6));
        range =
            'Last 7 days · ${first.day} ${_months[first.month - 1]} to '
            '${today.day} ${_months[today.month - 1]}';
      case DashPeriod.month:
        labels = _monthLabels;
        range = 'Last 4 weeks';
    }

    // 2) Two lists of zeros, one number per bar. Then add every
    //    transaction to its bar.
    final List<int> ins = List<int>.filled(labels.length, 0);
    final List<int> outs = List<int>.filled(labels.length, 0);

    for (final TransactionModel tx in all) {
      // The counting rule (see the top of this file).
      if (tx.reversed || tx.isReversal) continue;

      final DateTime when = tx.timestamp.toLocal();
      final int daysAgo = today.difference(_day(when)).inDays;

      // `slot` = which bar this transaction belongs to; null = outside the
      // period (too old, or dated in the future).
      final int? slot = switch (period) {
        DashPeriod.today =>
          daysAgo == 0
              // 08:00→0, 10:00→1 ... ; `clamp` keeps early/late scans in the
              // first/last bar.
              ? ((when.hour - _firstHour) ~/ 2)
                    .clamp(0, labels.length - 1)
                    .toInt()
              : null,
        DashPeriod.week =>
          (daysAgo >= 0 && daysAgo <= 6) ? 6 - daysAgo : null,
        // `~/` = whole-number division: days 0-6 → this wk, 7-13 → last wk...
        DashPeriod.month =>
          (daysAgo >= 0 && daysAgo <= 27) ? 3 - (daysAgo ~/ 7) : null,
      };
      if (slot == null) continue;

      final String direction = tx.direction.toUpperCase();
      if (direction == 'IN') {
        ins[slot] += tx.quantity;
      } else if (direction == 'OUT') {
        outs[slot] += tx.quantity;
      }
    }

    // 3) Package the result.
    final List<DashBucket> buckets = [
      for (int i = 0; i < labels.length; i++)
        DashBucket(label: labels[i], inQty: ins[i], outQty: outs[i]),
    ];

    int highlight = buckets.length - 1;
    for (int i = buckets.length - 1; i >= 0; i--) {
      if (buckets[i].hasData) {
        highlight = i;
        break;
      }
    }

    return DashSummary(
      period: period,
      buckets: buckets,
      inTotal: ins.fold<int>(0, (sum, v) => sum + v),
      outTotal: outs.fold<int>(0, (sum, v) => sum + v),
      highlight: highlight,
      rangeLabel: range,
    );
  }
}

/// The [count] newest transactions, newest first.
///
/// WHY not `list.sort(...)` and take 3?  Sorting the WHOLE history on every
/// rebuild just to read three rows is wasteful. This walks the list once and
/// only ever keeps [count] items.
List<TransactionModel> newestTransactions(
  List<TransactionModel> all,
  int count,
) {
  final List<TransactionModel> top = [];
  for (final TransactionModel tx in all) {
    // Find where tx belongs: after every item that is NEWER than it.
    int i = 0;
    while (i < top.length && top[i].timestamp.isAfter(tx.timestamp)) {
      i++;
    }
    if (i < count) {
      top.insert(i, tx);
      if (top.length > count) top.removeLast();
    }
  }
  return top;
}