import 'package:aral_project/SharedComponents/status_chip.dart';
import 'package:aral_project/StockKeeper/models/pending_transaction.dart';
import 'package:aral_project/StockKeeper/providers/pending_sync_provider.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_badge.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

// =====================================================================
// PENDING SYNC — what is saved on this phone and what reached the server.
//
// The page is split by what the keeper must DO:
//   NEEDS ATTENTION → failed (red outline + a Retry button)
//   WAITING         → saved on the phone, will be sent by itself
//   SYNCED · TODAY  → already on the server (history)
//
// Colour rules (same as the rest of the app):
//   yellow = waiting · red outline = failed · green tick = done.
// No colour is typed by hand here: everything comes from AppTheme.
// =====================================================================

class PendingSyncPage extends StatefulWidget {
  // (The logout icon was removed: logout is in the side menu, and the icon
  // here did nothing.)
  const PendingSyncPage({super.key, this.onBack});

  final VoidCallback? onBack;

  static Route<void> demoRoute() => MaterialPageRoute(
    builder: (_) => ChangeNotifierProvider(
      create: (_) => PendingSyncProvider.demo(),
      child: const PendingSyncPage(),
    ),
  );

  @override
  State<PendingSyncPage> createState() => _PendingSyncPageState();
}

class _PendingSyncPageState extends State<PendingSyncPage> {
  late final PendingSyncProvider _provider;

  /// The list rows, built ONCE per change of the data (not on every
  /// rebuild): a mix of String (section title) and PendingTransaction.
  late List<Object> _rows;

  @override
  void initState() {
    super.initState();
    // read = "give me the provider, but don't rebuild me because of it":
    // we rebuild ourselves, only when the DATA changes (listener below).
    _provider = context.read<PendingSyncProvider>();
    _rows = _buildRows(_provider.items);
    _provider.addListener(_onChanged);
  }

  @override
  void dispose() {
    _provider.removeListener(_onChanged); // always undo addListener
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() => _rows = _buildRows(_provider.items));
  }

  /// Splits the transactions by status, newest first, and puts a section
  /// title before each group.
  static List<Object> _buildRows(List<PendingTransaction> items) {
    // newest first (one sort here instead of one per build)
    final sorted = [...items]..sort((a, b) => b.savedAt.compareTo(a.savedAt));

    final failed = sorted.where((t) => t.status == SyncStatus.failed);
    final waiting = sorted.where((t) => t.status == SyncStatus.pending);
    final synced = sorted.where((t) => t.status == SyncStatus.synced);

    final rows = <Object>[];
    if (failed.isNotEmpty) {
      rows
        ..add('NEEDS ATTENTION')
        ..addAll(failed);
    }
    if (waiting.isNotEmpty) {
      rows
        ..add('WAITING')
        ..addAll(waiting);
    }
    // synced: one title per day → "SYNCED · TODAY", "SYNCED · YESTERDAY"…
    String? lastLabel;
    for (final t in synced) {
      final label = 'SYNCED · ${_dayLabel(t.savedAt)}';
      if (label != lastLabel) {
        rows.add(label);
        lastLabel = label;
      }
      rows.add(t);
    }
    return rows;
  }

  static String _dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays; // local time, not UTC
    if (diff == 0) return 'TODAY';
    if (diff == 1) return 'YESTERDAY';
    return DateFormat('d MMM yyyy').format(d).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Pending sync'),
        actions: const [
          ConnectivityBadge(),
          SizedBox(width: AppTheme.spaceMd),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(AppTheme.spaceLg),
        // +1 → the status card is the first row of the list
        itemCount: _rows.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) return const _StatusCard();
          final row = _rows[i - 1];
          if (row is String) {
            return _SectionTitle(row, first: i == 1);
          }
          final t = row as PendingTransaction;
          return _TransactionCard(t: t, onRetry: () => _provider.retry(t.id));
        },
      ),
    );
  }
}

/// The card at the top: one look for each situation.
///   sending → yellow outline, turning arrow, "Sending 1 of 2…"
///   waiting → yellow outline, clock, "2 transactions waiting"
///   done    → white card, green cloud-tick, "All caught up"
///   only failed rows left → no card (the red section says it all)
///
/// It watches ONLY the few numbers it needs (`select`), so it is the only
/// part of the page that rebuilds while a sync is running.
class _StatusCard extends StatelessWidget {
  const _StatusCard();

  @override
  Widget build(BuildContext context) {
    // A Dart record (a small bundle of values). Provider rebuilds this
    // widget only when one of these values really changes.
    final (waiting, failed, syncing, done, total, online) = context
        .select<PendingSyncProvider, (int, int, bool, int, int, bool)>(
          (p) => (
            p.waitingCount,
            p.failedCount,
            p.isSyncing,
            p.syncDone,
            p.syncTotal,
            p.isOnline,
          ),
        );

    // Nothing waiting, but something failed → the red section is enough.
    if (waiting == 0 && failed > 0 && !syncing) return const SizedBox.shrink();

    final TextTheme text = Theme.of(context).textTheme;
    final bool allDone = waiting == 0 && !syncing;

    final String title = syncing
        // while running, show the one being sent (done + 1)
        ? 'Sending ${done < total ? done + 1 : total} of $total…'
        : allDone
        ? 'All caught up'
        : '$waiting transaction${waiting == 1 ? '' : 's'} waiting';
    final String subtitle = syncing
        ? 'Keep the app open'
        : allDone
        ? 'Nothing is waiting on this phone'
        : online
        ? 'Sending starts automatically'
        : 'They will send when you\'re back online';

    final Widget icon = syncing
        ? const _SpinningIcon(Icons.sync_rounded, color: AppTheme.warningColor)
        : Icon(
            allDone ? Icons.cloud_done_outlined : Icons.schedule_rounded,
            color: allDone ? AppTheme.primaryColor : AppTheme.warningColor,
            size: AppTheme.iconLg,
          );

    return AnimatedContainer(
      duration: AppTheme.durBase,
      margin: const EdgeInsets.only(bottom: AppTheme.spaceLg),
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      decoration: BoxDecoration(
        // yellow = "careful / waiting"; white = calm
        color: allDone ? AppTheme.surfaceColor : AppTheme.warningContainer,
        borderRadius: AppTheme.borderRadiusMd,
        border: Border.all(
          color: allDone ? AppTheme.borderColor : AppTheme.warningBorder,
          width: allDone ? AppTheme.borderThin : AppTheme.borderMedium,
        ),
      ),
      child: Row(
        children: [
          // the same green50 icon tile as the other worker pages
          Container(
            width: AppTheme.badgeMd - AppTheme.spaceXs, // 40
            height: AppTheme.badgeMd - AppTheme.spaceXs,
            decoration: BoxDecoration(
              color: allDone ? AppTheme.secondaryContainer : null,
              borderRadius: AppTheme.borderRadiusSm,
            ),
            child: icon,
          ),
          const SizedBox(width: AppTheme.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleMedium),
                const SizedBox(height: 2),
                // dark text on the yellow card (never yellow-on-yellow)
                Text(
                  subtitle,
                  style: text.bodyMedium?.copyWith(
                    color: allDone
                        ? AppTheme.textColorSecondary
                        : AppTheme.textColorPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// An icon that turns round and round (used for the "sending" arrow).
class _SpinningIcon extends StatefulWidget {
  const _SpinningIcon(this.icon, {required this.color});

  final IconData icon;
  final Color color;

  @override
  State<_SpinningIcon> createState() => _SpinningIconState();
}

class _SpinningIconState extends State<_SpinningIcon>
    with SingleTickerProviderStateMixin {
  // one full turn every 1.1 seconds, forever (.. until the widget is removed)
  late final AnimationController _turns = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _turns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _turns,
      child: Icon(widget.icon, size: AppTheme.iconLg, color: widget.color),
    );
  }
}

/// "NEEDS ATTENTION" / "WAITING" / "SYNCED · TODAY".
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label, {required this.first});

  final String label;
  final bool first; // the first title needs no space above it

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        top: first ? 0 : AppTheme.spaceMd,
        bottom: AppTheme.spaceSm,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.6),
      ),
    );
  }
}

/// One transaction as a white card:
///   name · "IN · 20 pcs · WH1-A1-01" · note        [status chip]
/// A failed one has a red outline and a Retry button under it.
class _TransactionCard extends StatelessWidget {
  const _TransactionCard({required this.t, required this.onRetry});

  final PendingTransaction t;
  final VoidCallback onRetry;

  static final DateFormat _time = DateFormat('HH:mm');

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool failed = t.status == SyncStatus.failed;

    final String note = switch (t.status) {
      SyncStatus.synced => 'Synced · ${_time.format(t.syncedAt ?? t.savedAt)}',
      SyncStatus.failed => t.error ?? 'Sync failed',
      SyncStatus.pending => 'Saved on this phone · ${_time.format(t.savedAt)}',
    };

    // The shared chip: icon + dark word + coloured outline.
    final Widget chip = switch (t.status) {
      SyncStatus.pending => const StatusChip(kind: StatusKind.pending),
      SyncStatus.synced => const StatusChip(
        kind: StatusKind.active,
        label: 'Synced',
      ),
      SyncStatus.failed => const StatusChip(
        kind: StatusKind.inactive,
        label: 'Failed',
      ),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: AppTheme.spaceSm),
      // clip: the Retry button's ripple stays inside the rounded corners
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusMd,
        // error rule: a RED OUTLINE, never a red fill
        border: Border.all(
          color: failed ? AppTheme.errorColor : AppTheme.borderColor,
          width: failed ? AppTheme.borderMedium : AppTheme.borderThin,
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppTheme.spaceMd),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.itemName, style: text.titleMedium),
                      const SizedBox(height: AppTheme.spaceXs),
                      Text(
                        '${t.direction} · ${t.quantity} pcs · ${t.location}',
                        style: text.bodyMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        note,
                        // the failure reason is dark, not red: the red
                        // outline and the chip already say "error"
                        style: failed
                            ? text.bodySmall?.copyWith(
                                color: AppTheme.textColorPrimary,
                              )
                            : text.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppTheme.spaceSm),
                chip,
              ],
            ),
          ),
          if (failed) ...[
            const Divider(height: 1),
            // A real, full-width button (48 px): easy to hit.
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.primaryColor,
                  minimumSize: const Size.fromHeight(AppTheme.controlHeight),
                  shape: const RoundedRectangleBorder(),
                ),
                icon: const Icon(Icons.refresh_rounded, size: AppTheme.iconMd),
                label: const Text('Retry'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
