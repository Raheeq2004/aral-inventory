import 'package:aral_project/Admin/Models/staff_member.dart';
import 'package:aral_project/Admin/Models/worker_stats.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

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

// Avatar: the round "AS" badge

class StaffAvatar extends StatelessWidget {
  const StaffAvatar({super.key, required this.member, this.greyedOut = false});

  final StaffMember member;

  /// true for a deactivated worker → grey instead of coloured.
  final bool greyedOut;

  // (background, text) pairs. Each worker always gets the same pair, so
  // the list is easy to scan.
  static const List<(Color, Color)> _palette = [
    (AppTheme.primaryContainer, AppTheme.onPrimaryContainer),
    (AppTheme.secondaryContainer, AppTheme.onSecondaryContainer),
    (AppTheme.successContainer, AppTheme.successColor),
    (AppTheme.warningBorder, AppTheme.warningColor),
  ];

  @override
  Widget build(BuildContext context) {
    final seed = member.id.codeUnits.fold<int>(0, (sum, c) => sum + c);
    final (background, foreground) = greyedOut
        ? (AppTheme.borderColor, AppTheme.greyColor)
        : _palette[seed % _palette.length];

    return CircleAvatar(
      radius: 22,
      backgroundColor: background,
      child: Text(
        member.initials,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    );
  }
}

// Shared building blocks of the three cards

/// A Card with a coloured stripe on its left edge (the colour = the status).
class _AccentCard extends StatelessWidget {
  const _AccentCard({required this.accent, required this.child});

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias, // cut the stripe at the round corners
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: accent, width: 4)),
        ),
        child: child,
      ),
    );
  }
}

/// A small rounded label: "Active", "Deactivated", "2 h ago"…
class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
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

  /// true → "Deactivate" (red). false → "Activate" (green).
  final bool isDeactivate;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final color = isDeactivate ? AppTheme.errorColor : AppTheme.successColor;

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
                size: 20,
                color: color,
              ),
              const SizedBox(width: 12),
              Text(
                isDeactivate ? 'Deactivate' : 'Activate',
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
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
    return _AccentCard(
      accent: AppTheme.secondaryColor,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                StaffAvatar(member: member),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.fullName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textColorPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '@${member.username}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textColorSecondary,
                            ),
                          ),
                          _Pill(
                            icon: Icons.schedule_rounded,
                            label: 'Requested ${timeAgo(member.requestedAt)}',
                            background: AppTheme.secondaryContainer,
                            foreground: AppTheme.onSecondaryContainer,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onDecline,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Decline'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.errorColor,
                      side: BorderSide(
                        color: busy
                            ? AppTheme.borderColor
                            : AppTheme.errorColor,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: busy ? null : onApprove,
                    icon: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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
    final decidedText = decided == null ? '—' : shortDate(decided);

    return _AccentCard(
      accent: inactive ? AppTheme.greyColor : AppTheme.successColor,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
        child: Column(
          children: [
            Row(
              children: [
                StaffAvatar(member: member, greyedOut: inactive),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.fullName,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: inactive
                              ? AppTheme.greyColor
                              : AppTheme.textColorPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      // Wrap = a row that drops to a 2nd line on a narrow phone
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '@${member.username}',
                            style: TextStyle(
                              fontSize: 13,
                              color: inactive
                                  ? AppTheme.greyColor
                                  : AppTheme.textColorSecondary,
                            ),
                          ),
                          inactive
                              ? const _Pill(
                                  label: 'Deactivated',
                                  background: AppTheme.borderColor,
                                  foreground: AppTheme.textColorSecondary,
                                )
                              : const _Pill(
                                  label: 'Active',
                                  background: AppTheme.successContainer,
                                  foreground: AppTheme.successColor,
                                ),
                        ],
                      ),
                    ],
                  ),
                ),
                StaffMenuButton(
                  busy: busy,
                  isDeactivate: !inactive,
                  onSelected: inactive ? onActivate : onDeactivate,
                ),
              ],
            ),
            const SizedBox(height: 10),
            //  the details
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _StatBlock(
                        icon: Icons.swap_horiz_rounded,
                        color: AppTheme.primaryColor,
                        label: 'Transactions',
                        value: stats == null ? '…' : '${stats.total}',
                        detail: stats == null || stats.total == 0
                            ? null
                            : TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${stats.inCount} IN',
                                    style: const TextStyle(
                                      color: AppTheme.successColor,
                                    ),
                                  ),
                                  const TextSpan(text: ' · '),
                                  TextSpan(
                                    text: '${stats.outCount} OUT',
                                    style: const TextStyle(
                                      color: AppTheme.errorColor,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const _StatDivider(),
                    Expanded(
                      child: _StatBlock(
                        icon: inactive
                            ? Icons.block_rounded
                            : Icons.verified_outlined,
                        color: inactive
                            ? AppTheme.greyColor
                            : AppTheme.successColor,
                        label: inactive ? 'Deactivated' : 'Approved',
                        value: decidedText,
                      ),
                    ),
                    const _StatDivider(),
                    Expanded(
                      child: _StatBlock(
                        icon: Icons.history_rounded,
                        color: AppTheme.secondaryColor,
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

/// One cell of the details strip: icon + small label, then the value.
class _StatBlock extends StatelessWidget {
  const _StatBlock({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.detail,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  /// Optional small line under the value (e.g. "12 IN · 5 OUT").
  final InlineSpan? detail;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textColorSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppTheme.textColorPrimary,
          ),
        ),
        if (detail != null)
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text.rich(
              detail!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 36,
    margin: const EdgeInsets.symmetric(horizontal: 8),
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

    return _AccentCard(
      accent: AppTheme.errorColor,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        child: Row(
          children: [
            StaffAvatar(member: member),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    member.fullName,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textColorPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '@${member.username}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textColorSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  _Pill(
                    icon: Icons.cancel_outlined,
                    label: 'Declined · ${shortDate(when)}',
                    background: AppTheme.errorContainer,
                    foreground: AppTheme.errorColor,
                  ),
                ],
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
