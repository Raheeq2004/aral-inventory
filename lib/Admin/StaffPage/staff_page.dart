import 'package:aral_project/Admin/Models/staff_member.dart';
import 'package:aral_project/Admin/Models/worker_stats.dart';
import 'package:aral_project/Admin/StaffPage/staff_widgets.dart';
import 'package:aral_project/Admin/providers/staff_provider.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/SharedComponents/app_snackbar.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// THE STAFF PAGE (admin): Pending · Approved · Declined
//
// What it does:
//   • Pending  → Approve / Decline a sign-up request (with Undo)
//   • Approved → the active AND the deactivated workers (Deactivate asks
//                first, because the worker gets logged out)
//   • Declined → the log of declined requests (they can be activated)
//
// Performance: the "Transactions / Last active" numbers of every worker are
// counted in ONE pass over the transactions and kept until a transaction
// changes (see `_workerStats`), not on every rebuild.
// All messages use the app's one toast (showAppSnackBar).
// ─────────────────────────────────────────────────────────────────────────

class StaffPage extends StatefulWidget {
  const StaffPage({super.key});

  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late final TransactionData _txData;

  /// The per-worker numbers, counted once. `null` = not counted yet (or the
  /// transactions changed since).
  Map<String, WorkerStats>? _stats;

  /// The transactions change IN PLACE, so we can't compare lists. The
  /// provider tells us instead: every time it notifies, the numbers are
  /// thrown away and counted again at the next build.
  void _dropStats() => _stats = null;

  @override
  void initState() {
    super.initState();
    _txData = context.read<TransactionData>()..addListener(_dropStats);

    // "The tab opens on Pending when there are requests waiting."
    // Otherwise it opens on Approved.
    final hasWaiting = context.read<StaffProvider>().pendingCount > 0;
    _tabs = TabController(
      length: 3,
      vsync: this,
      initialIndex: hasWaiting ? 0 : 1,
    );
  }

  @override
  void dispose() {
    _txData.removeListener(_dropStats);
    _tabs.dispose();
    super.dispose();
  }

  /// One pass over ALL transactions for ALL workers. `null` = the
  /// transactions are still loading, so the tiles show "…" instead of a
  /// wrong 0.
  Map<String, WorkerStats>? _workerStats() {
    final list = _txData.transactionDataList;
    if (_txData.isLoading && list.isEmpty) return null;
    return _stats ??= WorkerStats.byWorker(list);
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
    return Column(
      children: [
        // the 3 tabs (their look comes from tabBarTheme in theme.dart)
        Material(
          color: AppTheme.surfaceColor,
          child: TabBar(
            controller: _tabs,
            tabs: const [
              Tab(child: _PendingTabLabel()),
              Tab(text: 'Approved'),
              Tab(text: 'Declined'),
            ],
          ),
        ),

        // the 3 lists
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              _PendingTab(onApprove: _approve, onDecline: _decline),
              _ApprovedTab(
                statsOf: _workerStats,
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
    required this.statsOf,
    required this.onDeactivate,
    required this.onActivate,
  });

  /// Gives the per-worker numbers (counted once by the page, see
  /// `_workerStats`).
  final Map<String, WorkerStats>? Function() statsOf;
  final void Function(StaffMember) onDeactivate;
  final void Function(StaffMember) onActivate;

  @override
  Widget build(BuildContext context) {
    final staff = context.watch<StaffProvider>();
    // watch = this tab is rebuilt when a transaction changes. The numbers
    // themselves come from the page's cache below.
    context.watch<TransactionData>();
    final stats = statsOf();

    return _StaffListView(
      members: staff.approved,
      isLoading: staff.isLoading,
      loadFailed: staff.loadFailed,
      emptyIcon: Icons.groups_outlined,
      emptyText: 'No approved workers yet.',
      itemBuilder: (m) => ApprovedStaffTile(
        key: ValueKey(m.id),
        member: m,
        stats: stats == null ? null : (stats[m.id] ?? WorkerStats.none),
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