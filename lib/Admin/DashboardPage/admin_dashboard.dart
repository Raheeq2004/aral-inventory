// =====================================================================
// ARAL Inventory – A1 · Admin Dashboard (v3, "simple in / out")
// =====================================================================
//
// What's on the page (top → bottom):
//   1) Greeting      "Good evening, Raheeq"
//   2) Switch        Today · Week · Month   (+ the dates it covers)
//   3) Three numbers +151 in · −20 out · +131 net   (only the signs are
//                    coloured: green / red, see SignedQuantity)
//   4) Chart         dark bar = IN, light bar = OUT, latest one highlighted
//   5) Recent        the 3 newest transactions → tap one to open it
//
// The pages (Transactions, Reports, Staff) are in the bottom bar, and the
// account items (Import items, Change password, Log out) are behind the
// round letter at the top right. Both live in admin_routing.dart.
//
// What changed compared to v2 (the "peach" version):
//   • No boxes: one calm surface, thin lines between rows.
//   • The worker's NAME is shown, not the raw Firebase id.
//   • Reversals (and the original they cancel) are NOT counted in the
//     numbers or the chart (see dashboard_stats.dart).
//   • A failed load shows a red-outlined note instead of looking like "0".
//   • "Recent" no longer sorts the whole history: it picks the 3 newest.
//   • "All warehouses" and the approvals message are gone (the Staff tab
//     already has the yellow number).
// =====================================================================

import 'package:aral_project/Admin/DashboardPage/dashboard_demo_data.dart';
import 'package:aral_project/Admin/DashboardPage/dashboard_stats.dart';
import 'package:aral_project/Admin/DashboardPage/in_out_chart.dart';
import 'package:aral_project/Admin/Models/staff_member.dart';
import 'package:aral_project/Admin/Models/transaction_filters.dart';
import 'package:aral_project/Admin/Models/transactions_model.dart';
import 'package:aral_project/Admin/TransactionDetailPage/transaction_detail.dart';
import 'package:aral_project/Admin/providers/filter_provider.dart';
import 'package:aral_project/Admin/providers/staff_provider.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/SharedComponents/direction_badge.dart';
import 'package:aral_project/SharedComponents/signed_quantity.dart';
import 'package:aral_project/SharedComponents/staged_reveal.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// `show DateFormat` → import ONLY DateFormat from intl.
// (intl also has a TextDirection class that clashes with Flutter's.)
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

/// StatefulWidget: this page REMEMBERS two things while it is open:
///   • which period the admin picked (Today / Week / Month)
///   • the opening animation (the parts that appear one after another)
/// Everything else (the transactions) comes from the TransactionData provider.
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key, this.onNavigateToTransactions});

  /// Given by AdminRouting: call it with 1 to switch to the Transactions tab.
  /// `Function(int)?` → a function that takes an int; `?` = may be null.
  final Function(int)? onNavigateToTransactions;

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard>
    with SingleTickerProviderStateMixin {
  // The opening lasts 1.3 s; each part says "I appear at millisecond X".
  static const RevealTimeline _timeline = RevealTimeline(1300);

  late final AnimationController _intro;

  /// What the admin sees first. Change this one word to start on Today.
  DashPeriod _period = DashPeriod.week;

  bool _motionChecked = false;

  @override
  void initState() {
    super.initState();
    // `vsync: this` ties the animation to the screen refresh, so it stops
    // when the page is not visible (saves battery).
    _intro = AnimationController(vsync: this, duration: _timeline.duration)
      ..forward();

    // A loud reminder in the console while the fake data is on.
    if (kDemoData) {
      debugPrint(
        '⚠️ DEMO DATA IS ON for the Dashboard '
        '(dashboard_demo_data.dart → kDemoData). Turn it off after the demo.',
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The phone's "reduce motion" setting: show everything at once.
    if (!_motionChecked && MediaQuery.disableAnimationsOf(context)) {
      _motionChecked = true;
      _intro.value = 1;
    }
  }

  @override
  void dispose() {
    _intro.dispose(); // always free a controller, or it leaks
    super.dispose();
  }

  // -------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------

  /// "Good morning / afternoon / evening" depending on the hour.
  static String _greeting() {
    final int hour = DateTime.now().hour; // 0..23
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  /// "Sara M." from a staff account (first name + the initial of the last).
  static String _shortName(StaffMember m) {
    final String first = m.firstName.trim();
    final String last = m.lastName.trim();
    return last.isEmpty ? first : '$first ${last[0].toUpperCase()}.';
  }

  /// "See all": opens the Transactions tab with NO filters.
  /// The filters live in TWO providers, so we clear both:
  ///   • TransactionFilterProvider → what the chips / sheet SHOW
  ///   • TransactionData           → what the list actually FILTERS
  void _openAllTransactions(BuildContext context) {
    // context.read = get the provider ONCE (no rebuild on changes).
    // Right choice inside onTap / onPressed.
    context.read<TransactionFilterProvider>().resetAll();
    context.read<TransactionData>().setFilters(TransactionFilters.none);
    // `?.call(1)` = call the function only if it's not null.
    widget.onNavigateToTransactions?.call(1);
  }

  /// One entry of the "reveal" animation: appears at [startMs] and rises
  /// a little while fading in.
  Widget _reveal(int startMs, Widget child) {
    return StagedReveal.ms(
      animation: _intro,
      timeline: _timeline,
      startMs: startMs,
      durationMs: 600,
      rise: AppTheme.spaceMd,
      child: child,
    );
  }

  // -------------------------------------------------------------------
  // build
  // -------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    // Consumer rebuilds ONLY this part when TransactionData calls
    // notifyListeners() (after loading, editing, reversing…).
    return Consumer<TransactionData>(
      builder: (context, data, child) {
        // Staff names, so a row says "Sara M." and not a long Firebase id.
        // `watch` = rebuild when the staff list changes (rare).
        final StaffProvider staff = context.watch<StaffProvider>();

        // First load: nothing yet → a spinner instead of fake zeros.
        if (data.isLoading && data.transactionDataList.isEmpty && !kDemoData) {
          return const Center(child: CircularProgressIndicator());
        }

        // TEMPORARY (demo): real transactions + invented ones.
        // When kDemoData is false this is simply the real list.
        final List<TransactionModel> all = withDemoData(
          data.transactionDataList,
          workerIds: [for (final StaffMember m in staff.approved) m.id],
        );

        // ---- everything the page shows, worked out once per rebuild ---
        final DashSummary summary = DashSummary.build(all, _period);
        final List<TransactionModel> recent = newestTransactions(all, 3);

        final Map<String, String> names = {
          // names of the invented workers (only used by the demo data)
          if (kDemoData) ...kDemoWorkerNames,
          for (final StaffMember m in staff.approved) m.id: _shortName(m),
        };
        final String? myUid = context.read<StaffAuthService>().currentUser?.uid;
        String workerOf(TransactionModel tx) =>
            names[tx.stockKeeperId] ??
            (tx.stockKeeperId == myUid
                ? 'You'
                : (staff.isLoading ? '' : 'Unknown'));

        // The admin's first name (saved on the account at sign-up).
        final String saved =
            (context.read<StaffAuthService>().currentUser?.displayName ?? '')
                .trim();
        final String firstName = saved.isEmpty
            ? 'Admin'
            : saved.split(' ').first;

        // RefreshIndicator = pull down to reload. It needs a scrollable
        // child, so the page is a ListView.
        return RefreshIndicator(
          onRefresh: data.getTransactions,
          color: AppTheme.primaryColor,
          // On a tablet the page stays a comfortable width, centred.
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                // Always scrollable, even when short, so pull-to-refresh works.
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.spaceLg,
                  AppTheme.spaceLg,
                  AppTheme.spaceLg,
                  AppTheme.space2xl,
                ),
                children: [
                  // 1) Greeting ------------------------------------------
                  _reveal(
                    0,
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${_greeting()},', style: text.bodyMedium),
                        Text(firstName, style: text.headlineMedium),
                      ],
                    ),
                  ),

                  // A failed load must NOT look like "no transactions".
                  if (data.loadFailed && !kDemoData) ...[
                    const SizedBox(height: AppTheme.spaceLg),
                    const _LoadFailedNote(),
                  ],

                  // 2) Today · Week · Month ------------------------------
                  const SizedBox(height: AppTheme.spaceXl),
                  _reveal(
                    120,
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _PeriodSwitch(
                          selected: _period,
                          // setState = "something I remember changed:
                          // redraw me".
                          onChanged: (p) => setState(() => _period = p),
                        ),
                        const SizedBox(height: AppTheme.spaceSm),
                        Text(summary.rangeLabel, style: text.bodySmall),
                      ],
                    ),
                  ),

                  // 3) in · out · net ------------------------------------
                  const SizedBox(height: AppTheme.spaceLg),
                  _reveal(220, _StatsRow(summary: summary)),

                  // 4) Chart ---------------------------------------------
                  const SizedBox(height: AppTheme.spaceLg),
                  _reveal(
                    320,
                    // The chart sits in a white card (AURORA).
                    _Card(
                      padding: const EdgeInsets.all(AppTheme.spaceMd),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InOutChart(summary: summary),
                          const SizedBox(height: AppTheme.spaceSm),
                          const InOutLegend(),
                          if (summary.isEmpty) ...[
                            const SizedBox(height: AppTheme.spaceMd),
                            // ONE quiet sentence (v2 said "nothing" 3 times).
                            Text(
                              _period == DashPeriod.today
                                  ? 'Quiet so far. The first scan of the day '
                                        'shows up here.'
                                  : 'No movements in this period.',
                              style: text.bodyMedium,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // 5) Recent activity -----------------------------------
                  const SizedBox(height: AppTheme.spaceXl),
                  _reveal(
                    480,
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Recent activity', style: text.titleLarge),
                            TextButton(
                              onPressed: () => _openAllTransactions(context),
                              child: const Text('See all'),
                            ),
                          ],
                        ),
                        if (recent.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppTheme.spaceMd,
                            ),
                            child: Text(
                              'No transactions yet.',
                              style: text.bodyMedium,
                            ),
                          )
                        else
                          // The three rows sit in ONE white card, with a thin
                          // line BETWEEN them (not before the first one).
                          _Card(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppTheme.spaceLg,
                            ),
                            child: Column(
                              children: [
                                for (int i = 0; i < recent.length; i++) ...[
                                  if (i > 0) const Divider(height: 1),
                                  _RecentRow(
                                    tx: recent[i],
                                    worker: workerOf(recent[i]),
                                  ),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// =====================================================================
// Small private widgets (only used by this page, so they live here)
// =====================================================================

/// A white card with a thin border: the surface of the stats, the chart and
/// the recent rows (AURORA). One widget, so they all look the same.
class _Card extends StatelessWidget {
  const _Card({required this.child, required this.padding});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusMd,
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: child,
    );
  }
}

/// Today · Week · Month: a grey pill track with a MINT pill (green outline)
/// on the choice.
class _PeriodSwitch extends StatelessWidget {
  const _PeriodSwitch({required this.selected, required this.onChanged});

  final DashPeriod selected;
  final ValueChanged<DashPeriod> onChanged;

  static const Map<DashPeriod, String> _words = {
    DashPeriod.today: 'Today',
    DashPeriod.week: 'Week',
    DashPeriod.month: 'Month',
  };

  @override
  Widget build(BuildContext context) {
    final TextStyle? label = Theme.of(context).textTheme.labelLarge;
    final bool still = MediaQuery.disableAnimationsOf(context);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(
        color: AppTheme.graphite100,
        borderRadius: AppTheme.borderRadiusSm,
      ),
      child: Row(
        children: [
          for (final DashPeriod p in DashPeriod.values)
            // Expanded = the three choices share the width equally.
            Expanded(
              child: Semantics(
                button: true,
                selected: p == selected,
                label: _words[p],
                excludeSemantics: true,
                child: InkWell(
                  onTap: () => onChanged(p),
                  borderRadius: AppTheme.borderRadiusSm,
                  child: AnimatedContainer(
                    duration: still ? Duration.zero : AppTheme.durBase,
                    curve: AppTheme.easeMove,
                    // 38 + the 3 px frame twice = 44 px: a comfortable touch.
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p == selected
                          ? AppTheme.primaryContainer
                          : Colors.transparent,
                      borderRadius: AppTheme.borderRadiusSm,
                      border: p == selected
                          ? Border.all(
                              color: AppTheme.primaryColor,
                              width: AppTheme.borderMedium,
                            )
                          : null,
                    ),
                    child: Text(
                      _words[p]!,
                      style: label?.copyWith(
                        color: p == selected
                            ? AppTheme.onSecondaryContainer
                            : AppTheme.textColorSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// +151 in  |  −20 out  |  +131 net  (one row, thin lines between).
class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.summary});

  final DashSummary summary;

  /// A signed number, or a plain grey "0" when there is nothing to sign.
  Widget _value(BuildContext context, String direction, int quantity) {
    final TextStyle big = Theme.of(context).textTheme.displaySmall!;
    if (quantity == 0) {
      return Text(
        '0',
        style: big.copyWith(
          fontWeight: FontWeight.bold,
          color: AppTheme.textColorSecondary,
        ),
      );
    }
    return SignedQuantity(direction: direction, quantity: quantity, style: big);
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle? small = Theme.of(context).textTheme.bodySmall;

    // net can be negative: then it is shown as an OUT-style "−" number.
    final int net = summary.net;
    final String netDirection = net >= 0 ? 'IN' : 'OUT';
    final int netAmount = net.abs();

    Widget cell(Widget value, String word, {bool first = false}) {
      return Expanded(
        child: Padding(
          padding: EdgeInsets.only(left: first ? 0 : AppTheme.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // FittedBox = shrink the number a little instead of overflowing
              // when it gets long (e.g. "+12,345" on a small phone).
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: value,
              ),
              Text(word, style: small),
            ],
          ),
        ),
      );
    }

    Widget line() => Container(
      width: 1,
      height: AppTheme.controlHeight - AppTheme.spaceXs,
      color: AppTheme.borderColor,
    );

    // `Semantics(container: true...)`: read as one sentence by TalkBack.
    return Semantics(
      container: true,
      label:
          'In ${summary.inTotal}, out ${summary.outTotal}, '
          'net $net',
      excludeSemantics: true,
      // AURORA: the three numbers sit in one white card.
      child: _Card(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spaceLg,
          vertical: AppTheme.spaceLg,
        ),
        child: Row(
          children: [
            cell(_value(context, 'IN', summary.inTotal), 'in', first: true),
            line(),
            cell(_value(context, 'OUT', summary.outTotal), 'out'),
            line(),
            cell(_value(context, netDirection, netAmount), 'net'),
          ],
        ),
      ),
    );
  }
}

/// One line of "Recent activity".
class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.tx, required this.worker});

  final TransactionModel tx;

  /// "Sara M." (can be empty while the staff list is still loading).
  final String worker;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final DateTime when = tx.timestamp.toLocal();
    final DateTime now = DateTime.now();
    final bool isToday =
        when.year == now.year && when.month == now.month && when.day == now.day;

    final String direction = tx.direction.toUpperCase();
    final String title = tx.itemCode.isNotEmpty
        ? tx.itemCode
        : (tx.itemName.isNotEmpty ? tx.itemName : 'Unknown item');

    // "Shelf B3 · Sara M. · Reversed": only the parts that exist.
    final String subtitle = [
      if (tx.locationCode.isNotEmpty) tx.locationCode,
      if (worker.isNotEmpty) worker,
      if (tx.reversed) 'Reversed' else if (tx.isReversal) 'Reversal',
    ].join(' · ');

    return InkWell(
      // A demo row is not a real transaction: tapping does nothing
      // (`onTap: null` also removes the ripple).
      onTap: isDemoTransaction(tx)
          ? null
          : () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TransactionDetailPage(transaction: tx),
              ),
            ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceMd),
        child: Row(
          children: [
            DirectionBadge(
              direction: direction,
              size: AppTheme.badgeSm + AppTheme.spaceSm, // 36
            ),
            const SizedBox(width: AppTheme.spaceMd),
            // Expanded + ellipsis: a long item name is cut with "…" and never
            // pushes the quantity off the screen.
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: text.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      style: text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppTheme.spaceMd),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SignedQuantity(
                  direction: direction,
                  quantity: tx.quantity,
                  reversed: tx.reversed,
                  style: text.titleMedium,
                ),
                Text(
                  // Today → the time; older → the date.
                  isToday
                      ? DateFormat('HH:mm').format(when)
                      : DateFormat('d MMM').format(when),
                  style: text.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown when the download failed: red OUTLINE + icon + dark text
/// (errors are never a solid red block, see theme.dart).
class _LoadFailedNote extends StatelessWidget {
  const _LoadFailedNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusMd,
        border: Border.all(
          color: AppTheme.errorColor,
          width: AppTheme.borderMedium,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: AppTheme.iconMd,
            color: AppTheme.errorColor,
          ),
          const SizedBox(width: AppTheme.spaceMd),
          Expanded(
            child: Text(
              'Couldn\'t load the latest transactions. '
              'Pull down to try again.',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: AppTheme.textColorPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
