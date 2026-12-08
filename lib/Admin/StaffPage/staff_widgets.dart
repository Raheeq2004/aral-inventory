import 'package:aral_project/Admin/Models/staff_member.dart';
import 'package:aral_project/Admin/Models/worker_stats.dart';
import 'package:aral_project/SharedComponents/status_chip.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

// ─────────────────────────────────────────────────────────────────────────
// THE WIDGETS OF THE STAFF PAGE
//
//   PendingRequestCard  – a sign-up request:  [Decline] [Approve]
//   ApprovedStaffTile   – a worker (active, or deactivated = grey)
//   DeclinedStaffTile   – a declined request
//
// The look follows the app's colour rule:
//   • the STATUS is shown only by the shared StatusChip
//     (Pending = yellow · Active = green border · Deactivated/Declined =
//     red border) — no coloured stripes, no coloured fills;
//   • IN and OUT are plain words; avatars are one calm green.
// All colours, sizes and fonts come from AppTheme / the text theme.
// ─────────────────────────────────────────────────────────────────────────

// Small helpers

/// "just now" · "12 min ago" · "2 h ago" · "yesterday" · "3 days ago" ·
/// "12 Nov 2026"
String timeAgo(DateTime time, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final diff = n.difference(time);
  if (diff.inMinutes < 1) return 'just now';

  // Compare CALENDAR days (not 24-hour blocks): 11 pm yesterday is
  // "yesterday" even if it was only 2 hours ago. (UTC avoids daylight-saving
  // surprises.)
  final today = DateTime.utc(n.year, n.month, n.day);
  final day = DateTime.utc(time.year, time.month, time.day);
  final days = today.difference(day).inDays;

  if (days == 0) {
    return diff.inMinutes < 60
        ? '${diff.inMinutes} min ago'
        : '${diff.inHours} h ago';
  }
  if (days == 1) return 'yesterday';
  if (days < 7) return '$days days ago';
  return shortDate(time);
}

/// "24 Nov 2026"
String shortDate(DateTime time) => DateFormat('d MMM yyyy').format(time);

/// "24 Nov" for this year, "24 Nov 2025" for another year. Short enough
/// for the narrow cells of the details strip.
String _shortDay(DateTime time) {
  final sameYear = time.year == DateTime.now().year;
  return DateFormat(sameYear ? 'd MMM' : 'd MMM yyyy').format(time);
}

// Avatar: the round "AS" badge

class StaffAvatar extends StatelessWidget {
  const StaffAvatar({super.key, required this.member, this.greyedOut = false});

  final StaffMember member;

  /// true for a deactivated worker → grey instead of green.
  final bool greyedOut;

  @override
  Widget build(BuildContext context) {
    // One calm green for everybody. (Before, each worker had its own colour,
    // and one of them was yellow, which is the colour of "Pending".)
    final (background, foreground) = greyedOut
        ? (AppTheme.borderColor, AppTheme.greyColor)
        : (AppTheme.secondaryContainer, AppTheme.onSecondaryContainer);

    // AURORA: a thin green ring around the mint circle (grey when the
    // worker is deactivated). The ring is a Container with a border; the
    // CircleAvatar sits inside it.
    return Container(
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: greyedOut ? AppTheme.borderColor : AppTheme.green300,
          width: AppTheme.borderMedium,
        ),
      ),
      child: CircleAvatar(
        radius: AppTheme.badgeMd / 2 - 3,
        backgroundColor: background,
        child: Text(
          member.initials,
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(color: foreground),
        ),
      ),
    );
  }
}

// Shared building blocks of the three cards

/// Avatar on the left; name, @username and the status chip on the right.
/// [greyed] = a deactivated worker (grey name and username).
class _Identity extends StatelessWidget {
  const _Identity({
    required this.member,
    required this.chip,
    this.greyed = false,
  });

  final StaffMember member;
  final Widget chip;
  final bool greyed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        StaffAvatar(member: member, greyedOut: greyed),
        const SizedBox(width: AppTheme.spaceMd),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.fullName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium?.copyWith(
                  color: greyed ? AppTheme.greyColor : null,
                ),
              ),
              Text(
                '@${member.username}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(
                  color: greyed ? AppTheme.greyColor : null,
                ),
              ),
              const SizedBox(height: AppTheme.spaceXs),
              chip,
            ],
          ),
        ),
      ],
    );
  }
}

// The ⋮ menu (one item: Deactivate for active workers, Activate otherwise)

class StaffMenuButton extends StatelessWidget {
  const StaffMenuButton({
    super.key,
    required this.busy,
    required this.isDeactivate,
    required this.onSelected,
  });

  /// true while this account is being saved → a small spinner instead.
  final bool busy;

  /// true → "Deactivate". false → "Activate".
  final bool isDeactivate;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return const SizedBox.square(
        dimension: AppTheme.controlHeight,
        child: Center(
          child: SizedBox(
            width: AppTheme.iconMd,
            height: AppTheme.iconMd,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    return PopupMenuButton<bool>(
      tooltip: 'More',
      icon: const Icon(Icons.more_vert, color: AppTheme.textColorSecondary),
      onSelected: (_) => onSelected(),
      itemBuilder: (_) => [
        PopupMenuItem<bool>(
          value: isDeactivate,
          child: Row(
            children: [
              Icon(
                isDeactivate
                    ? Icons.block_rounded
                    : Icons.check_circle_outline_rounded,
                size: AppTheme.iconMd,
              ),
              const SizedBox(width: AppTheme.spaceMd),
              Text(
                isDeactivate ? 'Deactivate' : 'Activate',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// PENDING tab: a request card with Decline / Approve

class PendingRequestCard extends StatelessWidget {
  const PendingRequestCard({
    super.key,
    required this.member,
    required this.busy,
    required this.onApprove,
    required this.onDecline,
  });

  final StaffMember member;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLg),
        child: Column(
          children: [
            _Identity(
              member: member,
              chip: StatusChip(
                kind: StatusKind.pending,
                label: 'Requested ${timeAgo(member.requestedAt)}',
              ),
            ),
            const SizedBox(height: AppTheme.spaceMd),
            Row(
              children: [
                // Decline = an outlined button with a GREY line and dark
                // text, so "Approve" (green) is clearly the main choice.
                // Red is kept for errors, not for a normal choice.
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onDecline,
                    icon: const Icon(Icons.close_rounded, size: AppTheme.iconMd),
                    label: const Text('Decline'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.textColorPrimary,
                      side: const BorderSide(
                        color: AppTheme.greyColor,
                        width: AppTheme.borderMedium,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppTheme.spaceMd),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: busy ? null : onApprove,
                    icon: busy
                        ? const SizedBox(
                            width: AppTheme.iconSm,
                            height: AppTheme.iconSm,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppTheme.textColorPrimary,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: AppTheme.iconMd),
                    label: const Text('Approve'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// APPROVED tab: a worker row (grey when deactivated)

class ApprovedStaffTile extends StatelessWidget {
  const ApprovedStaffTile({
    super.key,
    required this.member,
    required this.stats,
    required this.busy,
    required this.onDeactivate,
    required this.onActivate,
  });

  final StaffMember member;

  /// What this worker has done so far. `null` = transactions still loading.
  final WorkerStats? stats;
  final bool busy;
  final VoidCallback onDeactivate;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final inactive = member.status == StaffStatus.inactive;
    final stats = this.stats;
    final lastActivity = stats?.lastActivity;

    // `decidedAt` = the day the admin last approved / activated (or, for a
    // deactivated worker, deactivated) this account.
    final decided = member.decidedAt;
    final decidedText = decided == null ? '—' : _shortDay(decided);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.spaceLg,
          AppTheme.spaceLg,
          AppTheme.spaceXs,
          AppTheme.spaceLg,
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _Identity(
                    member: member,
                    greyed: inactive,
                    chip: StatusChip(
                      kind: inactive ? StatusKind.inactive : StatusKind.active,
                      label: inactive ? 'Deactivated' : null,
                    ),
                  ),
                ),
                StaffMenuButton(
                  busy: busy,
                  isDeactivate: !inactive,
                  onSelected: inactive ? onActivate : onDeactivate,
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceMd),
            // the details: three cells in one soft box
            Padding(
              padding: const EdgeInsets.only(right: AppTheme.spaceMd),
              child: Container(
                padding: const EdgeInsets.all(AppTheme.spaceMd),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundColor,
                  borderRadius: AppTheme.borderRadiusSm,
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _StatBlock(
                        label: 'Transactions',
                        value: stats == null ? '…' : '${stats.total}',
                        // IN / OUT are plain words (no colours)
                        detail: stats == null || stats.total == 0
                            ? null
                            : '${stats.inCount} IN · ${stats.outCount} OUT',
                      ),
                    ),
                    const _StatDivider(),
                    Expanded(
                      child: _StatBlock(
                        label: inactive ? 'Deactivated' : 'Approved',
                        value: decidedText,
                      ),
                    ),
                    const _StatDivider(),
                    Expanded(
                      child: _StatBlock(
                        label: 'Last active',
                        value: stats == null
                            ? '…'
                            : (lastActivity == null
                                  ? 'No activity'
                                  : timeAgo(lastActivity)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One cell of the details strip: a small label, the value, and an optional
/// small line under it.
class _StatBlock extends StatelessWidget {
  const _StatBlock({required this.label, required this.value, this.detail});

  final String label;
  final String value;

  /// Optional small line under the value (e.g. "12 IN · 5 OUT").
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.bodySmall,
        ),
        const SizedBox(height: AppTheme.spaceXs),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.labelLarge,
        ),
        if (detail != null)
          Text(
            detail!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall,
          ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: AppTheme.borderThin,
    height: AppTheme.badgeMd - AppTheme.spaceSm, // 36
    margin: const EdgeInsets.symmetric(horizontal: AppTheme.spaceSm),
    color: AppTheme.borderColor,
  );
}

// DECLINED tab: the log (newest first) with the date

class DeclinedStaffTile extends StatelessWidget {
  const DeclinedStaffTile({
    super.key,
    required this.member,
    required this.busy,
    required this.onActivate,
  });

  final StaffMember member;
  final bool busy;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final when = member.decidedAt ?? member.requestedAt;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.spaceLg,
          AppTheme.spaceMd,
          AppTheme.spaceXs,
          AppTheme.spaceMd,
        ),
        child: Row(
          children: [
            Expanded(
              child: _Identity(
                member: member,
                chip: StatusChip(
                  kind: StatusKind.inactive,
                  label: 'Declined · ${shortDate(when)}',
                ),
              ),
            ),
            StaffMenuButton(
              busy: busy,
              isDeactivate: false, // a declined person can only be ACTIVATED
              onSelected: onActivate,
            ),
          ],
        ),
      ),
    );
  }
}