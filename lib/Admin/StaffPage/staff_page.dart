import 'package:aral_project/Admin/Models/staff_member.dart';
import 'package:aral_project/Admin/Models/worker_stats.dart';
import 'package:aral_project/Admin/StaffPage/staff_widgets.dart';
import 'package:aral_project/Admin/providers/staff_provider.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
// import 'package:aral_project/SharedComponents/peach_hero_card.dart';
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
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  /// Approve / Decline / Deactivate / Activate need the internet, like edit
  /// and reverse on the transaction detail page.
  Future<bool> _isOnline(ScaffoldMessengerState messenger) async {
    final online = await ConnectivityService.instance.checkInitialConnection();
    if (!online) {
      _showError(messenger, "No connection. Try again when you're online.");
    }
    return online;
  }

  void _showError(ScaffoldMessengerState messenger, String text) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: AppTheme.errorColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _showInfo(ScaffoldMessengerState messenger, String text) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
      );
  }

  /// "Ahmad Khaled Saleh approved   [Undo]" for 5 seconds.
  void _showUndo(
    ScaffoldMessengerState messenger,
    StaffProvider staff,
    String text,
    String id,
  ) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          // A SnackBar with an action never closes by itself unless
          // persist is false. The design says Undo lasts 5 seconds.
          persist: false,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => _undo(messenger, staff, id),
          ),
        ),
      );
  }

  Future<void> _undo(
    ScaffoldMessengerState messenger,
    StaffProvider staff,
    String id,
  ) async {
    if (!await _isOnline(messenger)) return;
    try {
      await staff.undoDecision(id);
    } catch (_) {
      _showError(messenger, "Couldn't undo. Try again.");
    }
  }

  Future<void> _approve(StaffMember m) async {
    final staff = context.read<StaffProvider>();
    final messenger = ScaffoldMessenger.of(context);
    if (!await _isOnline(messenger)) return;
    try {
      await staff.approve(m.id);
    } catch (_) {
      _showError(messenger, "Couldn't approve. Try again.");
      return;
    }
    _showUndo(messenger, staff, '${m.fullName} approved', m.id);
  }

  Future<void> _decline(StaffMember m) async {
    final staff = context.read<StaffProvider>();
    final messenger = ScaffoldMessenger.of(context);
    if (!await _isOnline(messenger)) return;
    try {
      await staff.decline(m.id);
    } catch (_) {
      _showError(messenger, "Couldn't decline. Try again.");
      return;
    }
    _showUndo(messenger, staff, '${m.fullName} declined', m.id);
  }

  Future<void> _deactivate(StaffMember m) async {
    final staff = context.read<StaffProvider>();
    final messenger = ScaffoldMessenger.of(context);
    if (!await _isOnline(messenger)) return;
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
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.errorColor),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await staff.deactivate(m.id);
    } catch (_) {
      _showError(messenger, "Couldn't deactivate. Try again.");
      return;
    }
    _showInfo(messenger, '${m.fullName} deactivated');
  }

  /// Activating is safe, so there is no dialog.
  Future<void> _activate(StaffMember m) async {
    final staff = context.read<StaffProvider>();
    final messenger = ScaffoldMessenger.of(context);
    if (!await _isOnline(messenger)) return;
    try {
      await staff.activate(m.id);
    } catch (_) {
      _showError(messenger, "Couldn't activate. Try again.");
      return;
    }
    _showInfo(messenger, '${m.fullName} activated');
  }

  // SCREEN
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // the 3 tabs
        Material(
          color: AppTheme.surfaceColor,
          child: TabBar(
            controller: _tabs,
            labelColor: AppTheme.primaryColor,
            unselectedLabelColor: AppTheme.textColorSecondary,
            indicatorColor: AppTheme.secondaryColor,
            indicatorWeight: 3,
            dividerColor: AppTheme.borderColor,
            labelStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
            unselectedLabelStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            tabs: const [
              Tab(child: _PendingTabLabel()),
              Tab(text: 'Approved'),
              Tab(text: 'Declined'),
            ],
          ),
        ),

        //  the 3 lists
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              _PendingTab(onApprove: _approve, onDecline: _decline),
              _ApprovedTab(onDeactivate: _deactivate, onActivate: _activate),
              _DeclinedTab(onActivate: _activate),
            ],
          ),
        ),
      ],
    );
  }
}

// Tab label: "Pending" + the peach count chip (hidden at 0)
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
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: AppTheme.secondaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.onSecondaryContainer,
              ),
            ),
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
  const _ApprovedTab({required this.onDeactivate, required this.onActivate});

  final void Function(StaffMember) onDeactivate;
  final void Function(StaffMember) onActivate;

  @override
  Widget build(BuildContext context) {
    final staff = context.watch<StaffProvider>();
    final transactions = context.watch<TransactionData>();

    // One pass over the transactions for ALL workers. null = still loading,
    // so the tiles show "…" instead of a wrong 0.
    final list = transactions.transactionDataList;
    final stats = transactions.isLoading && list.isEmpty
        ? null
        : WorkerStats.byWorker(list);

    final active = staff.approved
        .where((m) => m.status == StaffStatus.approved)
        .length;

    return _StaffListView(
      members: staff.approved,
      isLoading: staff.isLoading,
      loadFailed: staff.loadFailed,
      emptyIcon: Icons.groups_outlined,
      emptyText: 'No approved workers yet.',
      // header: PeachHeroCard(
      //   title: 'Active workers',
      //   value: '$active',
      //   subtitle:
      //       '${staff.pendingCount} pending · '
      //       '${staff.approved.length - active} deactivated · '
      //       '${staff.declined.length} declined',
      //   icon: Icons.groups_rounded,
      // ),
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
    this.header,
  });

  final List<StaffMember> members;
  final bool isLoading;
  final bool loadFailed;
  final IconData emptyIcon;
  final String emptyText;
  final Widget Function(StaffMember) itemBuilder;

  /// Optional card above the first row (it scrolls away with the list).
  final Widget? header;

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
    final hasHeader = header != null;
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: members.length + (hasHeader ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        if (hasHeader && i == 0) return header!;
        return itemBuilder(members[i - (hasHeader ? 1 : 0)]);
      },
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
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppTheme.greyColor),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.textColorSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
