import 'package:aral_project/Admin/Models/staff_member.dart';
import 'package:aral_project/Admin/Models/transactions_model.dart';
import 'package:aral_project/Admin/Models/worker_stats.dart';
import 'package:aral_project/Admin/StaffPage/staff_widgets.dart';
import 'package:aral_project/Admin/providers/staff_provider.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/SharedComponents/app_snackbar.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class StaffPage extends StatefulWidget {
  const StaffPage({super.key});

  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  // The colour of the line under the selected tab = what that tab MEANS:
  // Pending = yellow · Approved = green · Declined = red (same order as
  // the tabs).
  static const List<Color> _tabColors = [
    AppTheme.warningBorder,
    AppTheme.successColor,
    AppTheme.errorColor,
  ];

  /// The line's colour at a tab position. While the admin swipes, the
  /// position is BETWEEN two tabs (1.4 = 40% of the way from Approved to
  /// Declined), so the colour fades from one to the other with the line.
  Color _lineColor(double position) {
    final last = _tabColors.length - 1;
    final from = position.floor().clamp(0, last);
    final to = position.ceil().clamp(0, last);
    return Color.lerp(_tabColors[from], _tabColors[to], position - from)!;
  }

  // Every worker's numbers, counted ONCE and kept until the list of
  // transactions changes (not on every rebuild of the screen).
  Map<String, WorkerStats> _stats = const {};
  int _statsCountedFor = -1; // how many transactions that count was made on

  Map<String, WorkerStats> _statsOf(List<TransactionModel> all) {
    // A new transaction (or a reversal) always changes the length, so the
    // length is enough to know the numbers are out of date.
    if (all.length != _statsCountedFor) {
      _stats = WorkerStats.byWorker(all);
      _statsCountedFor = all.length;
    }
    return _stats;
  }

  @override
  void initState() {
    super.initState();

    // "The tab opens on Pending when there are requests waiting."
    // Otherwise it opens on Approved.
    final hasWaiting = context.read<StaffProvider>().pendingCount > 0;
    _tabs = TabController(
      length: 3,
      vsync: this,
      initialIndex: hasWaiting ? 0 : 1,
    );

    // Fix 2.6: the app keeps only the last 90 days in memory, but each
    // worker's totals here count ALL their transactions. So load the full
    // history once, after the first frame (a download can't start while
    // the page is being built). The cards update when it arrives.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<TransactionData>().loadAll();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  // ── messages ────────────────────────────────────────────────────────

  void _showError(String text) {
    if (mounted) showAppSnackBar(context, text, isError: true);
  }

  void _showInfo(String text) {
    if (mounted) showAppSnackBar(context, text);
  }

  /// "Ahmad Khaled Saleh approved   [Undo]"
  void _showUndo(StaffProvider staff, String text, String id) {
    if (!mounted) return;
    showAppSnackBar(
      context,
      text,
      action: SnackBarAction(label: 'Undo', onPressed: () => _undo(staff, id)),
    );
  }

  // ── what the admin can do ───────────────────────────────────────────

  /// Approve / Decline / Deactivate / Activate need the internet, like edit
  /// and reverse on the transaction detail page.
  Future<bool> _isOnline() async {
    final online = await ConnectivityService.instance.checkInitialConnection();
    if (!online) _showError("No connection. Try again when you're online.");
    return online;
  }

  Future<void> _undo(StaffProvider staff, String id) async {
    if (!await _isOnline()) return;
    try {
      await staff.undoDecision(id);
    } catch (_) {
      _showError("Couldn't undo. Try again.");
    }
  }

  Future<void> _approve(StaffMember m) async {
    final staff = context.read<StaffProvider>();
    if (!await _isOnline()) return;
    try {
      await staff.approve(m.id);
    } catch (_) {
      _showError("Couldn't approve. Try again.");
      return;
    }
    _showUndo(staff, '${m.fullName} approved', m.id);
  }

  Future<void> _decline(StaffMember m) async {
    final staff = context.read<StaffProvider>();
    if (!await _isOnline()) return;
    try {
      await staff.decline(m.id);
    } catch (_) {
      _showError("Couldn't decline. Try again.");
      return;
    }
    _showUndo(staff, '${m.fullName} declined', m.id);
  }

  Future<void> _deactivate(StaffMember m) async {
    final staff = context.read<StaffProvider>();
    if (!await _isOnline()) return;
    if (!mounted) return;

    // No Undo here: a dialog asks FIRST instead, because the worker gets
    // logged out and can't scan.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Deactivate ${m.fullName}?'),
        content: const Text(
          "They won't be able to log in until you activate their account "
          'again. Their past transactions stay as they are.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await staff.deactivate(m.id);
    } catch (_) {
      _showError("Couldn't deactivate. Try again.");
      return;
    }
    _showInfo('${m.fullName} deactivated');
  }

  /// Activating is safe, so there is no dialog.
  Future<void> _activate(StaffMember m) async {
    final staff = context.read<StaffProvider>();
    if (!await _isOnline()) return;
    try {
      await staff.activate(m.id);
    } catch (_) {
      _showError("Couldn't activate. Try again.");
      return;
    }
    _showInfo('${m.fullName} activated');
  }

  // ── screen ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Rebuild this page only when the NUMBER of transactions changes (the
    // admin screens stay alive behind each other, so watching the whole
    // list would rebuild it for every change anywhere).
    context.select<TransactionData, int>((d) => d.transactionDataList.length);
    final statsLoading = context.select<TransactionData, bool>(
      (d) => d.isLoading && d.transactionDataList.isEmpty,
    );
    final stats = _statsOf(context.read<TransactionData>().transactionDataList);

    return Column(
      children: [
        // the 3 tabs (their look comes from tabBarTheme in theme.dart; only
        // the colour of the line changes, with the selected tab)
        Material(
          color: AppTheme.surfaceColor,
          // `_tabs.animation` moves 0 → 1 → 2 as the tabs change, so the
          // line's colour is recomputed on every step of the slide.
          child: AnimatedBuilder(
            animation: _tabs.animation!,
            builder: (context, _) => TabBar(
              controller: _tabs,
              indicatorColor: _lineColor(_tabs.animation!.value),
              tabs: const [
                Tab(child: _PendingTabLabel()),
                Tab(text: 'Approved'),
                Tab(text: 'Declined'),
              ],
            ),
          ),
        ),

        // the 3 lists
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              _PendingTab(onApprove: _approve, onDecline: _decline),
              _ApprovedTab(
                stats: stats,
                statsLoading: statsLoading,
                onDeactivate: _deactivate,
                onActivate: _activate,
              ),
              _DeclinedTab(onActivate: _activate),
            ],
          ),
        ),
      ],
    );
  }
}

// Tab label: "Pending" + the yellow count (hidden at 0), the same yellow as
// the number on the Staff icon of the bottom bar.
class _PendingTabLabel extends StatelessWidget {
  const _PendingTabLabel();

  @override
  Widget build(BuildContext context) {
    // `select` = rebuild ONLY when this one number changes
    final count = context.select<StaffProvider, int>((s) => s.pendingCount);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Pending'),
        if (count > 0) ...[
          const SizedBox(width: AppTheme.spaceSm),
          Badge.count(
            count: count,
            backgroundColor: AppTheme.warningBorder,
            textColor: AppTheme.textColorPrimary,
          ),
        ],
      ],
    );
  }
}

// The 3 lists. Each one only picks its list and its row widget; the
// common work (loading / empty / scrolling) is in _StaffListView.

class _PendingTab extends StatelessWidget {
  const _PendingTab({required this.onApprove, required this.onDecline});

  final void Function(StaffMember) onApprove;
  final void Function(StaffMember) onDecline;

  @override
  Widget build(BuildContext context) {
    final staff = context.watch<StaffProvider>();
    return _StaffListView(
      members: staff.pending,
      isLoading: staff.isLoading,
      loadFailed: staff.loadFailed,
      emptyIcon: Icons.inbox_outlined,
      emptyText: 'No requests right now. New sign-ups will show up here.',
      itemBuilder: (m) => PendingRequestCard(
        key: ValueKey(m.id),
        member: m,
        busy: staff.isBusy(m.id),
        onApprove: () => onApprove(m),
        onDecline: () => onDecline(m),
      ),
    );
  }
}

class _ApprovedTab extends StatelessWidget {
  const _ApprovedTab({
    required this.stats,
    required this.statsLoading,
    required this.onDeactivate,
    required this.onActivate,
  });

  final Map<String, WorkerStats> stats;
  final bool statsLoading;
  final void Function(StaffMember) onDeactivate;
  final void Function(StaffMember) onActivate;

  @override
  Widget build(BuildContext context) {
    final staff = context.watch<StaffProvider>();

    return _StaffListView(
      members: staff.approved,
      isLoading: staff.isLoading,
      loadFailed: staff.loadFailed,
      emptyIcon: Icons.groups_outlined,
      emptyText: 'No approved workers yet.',
      itemBuilder: (m) => ApprovedStaffTile(
        key: ValueKey(m.id),
        member: m,
        stats: stats[m.id] ?? WorkerStats.none,
        statsLoading: statsLoading,
        busy: staff.isBusy(m.id),
        onDeactivate: () => onDeactivate(m),
        onActivate: () => onActivate(m),
      ),
    );
  }
}

class _DeclinedTab extends StatelessWidget {
  const _DeclinedTab({required this.onActivate});

  final void Function(StaffMember) onActivate;

  @override
  Widget build(BuildContext context) {
    final staff = context.watch<StaffProvider>();
    return _StaffListView(
      members: staff.declined,
      isLoading: staff.isLoading,
      loadFailed: staff.loadFailed,
      emptyIcon: Icons.history_rounded,
      emptyText: 'No declined requests.',
      itemBuilder: (m) => DeclinedStaffTile(
        key: ValueKey(m.id),
        member: m,
        busy: staff.isBusy(m.id),
        onActivate: () => onActivate(m),
      ),
    );
  }
}

class _StaffListView extends StatelessWidget {
  const _StaffListView({
    required this.members,
    required this.isLoading,
    required this.loadFailed,
    required this.emptyIcon,
    required this.emptyText,
    required this.itemBuilder,
  });

  final List<StaffMember> members;
  final bool isLoading;
  final bool loadFailed;
  final IconData emptyIcon;
  final String emptyText;
  final Widget Function(StaffMember) itemBuilder;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (loadFailed) {
      return const _EmptyState(
        icon: Icons.cloud_off_rounded,
        text: "Couldn't load the staff list. Check your connection.",
      );
    }
    if (members.isEmpty) {
      return _EmptyState(icon: emptyIcon, text: emptyText);
    }

    // ListView.builder only builds the rows that are on screen, so a long
    // list stays fast.
    return ListView.separated(
      padding: const EdgeInsets.all(AppTheme.spaceLg),
      itemCount: members.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppTheme.spaceMd),
      itemBuilder: (_, i) => itemBuilder(members[i]),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.space2xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: AppTheme.badgeMd, color: AppTheme.greyColor),
            const SizedBox(height: AppTheme.spaceMd),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
