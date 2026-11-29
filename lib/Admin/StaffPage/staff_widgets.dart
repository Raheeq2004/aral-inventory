import 'package:aral_project/Admin/Models/staff_member.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
// `show DateFormat` = import ONLY DateFormat from intl (same as the
// transaction detail page does, to avoid a name clash).
import 'package:intl/intl.dart' show DateFormat;

// ═══════════════════════════════════════════════════════════════
// Small helpers
// ═══════════════════════════════════════════════════════════════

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

// ═══════════════════════════════════════════════════════════════
// Avatar: the round "AS" badge
// ═══════════════════════════════════════════════════════════════

class StaffAvatar extends StatelessWidget {
  const StaffAvatar({super.key, required this.member, this.greyedOut = false});

  final StaffMember member;

  /// true for a deactivated worker → grey instead of blue.
  final bool greyedOut;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 22,
      backgroundColor: greyedOut
          ? AppTheme.borderColor
          : AppTheme.primaryContainer,
      child: Text(
        member.initials,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: greyedOut ? AppTheme.greyColor : AppTheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// The ⋮ menu (one item: Deactivate for active workers, Activate otherwise)
// ═══════════════════════════════════════════════════════════════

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

// ═══════════════════════════════════════════════════════════════
// PENDING tab: a request card with Decline / Approve
// ═══════════════════════════════════════════════════════════════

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
                      const SizedBox(height: 2),
                      Text(
                        '@${member.username} · ${timeAgo(member.requestedAt)}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textColorSecondary,
                        ),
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

// ═══════════════════════════════════════════════════════════════
// APPROVED tab: a worker row (grey when deactivated)
// ═══════════════════════════════════════════════════════════════

class ApprovedStaffTile extends StatelessWidget {
  const ApprovedStaffTile({
    super.key,
    required this.member,
    required this.busy,
    required this.onDeactivate,
    required this.onActivate,
  });

  final StaffMember member;
  final bool busy;
  final VoidCallback onDeactivate;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final inactive = member.status == StaffStatus.inactive;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        child: Row(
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
                      if (inactive) const _DeactivatedChip(),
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
      ),
    );
  }
}

class _DeactivatedChip extends StatelessWidget {
  const _DeactivatedChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.borderColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Text(
        'Deactivated',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppTheme.textColorSecondary,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// DECLINED tab: the log (newest first) with the date
// ═══════════════════════════════════════════════════════════════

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
                  Row(
                    children: [
                      const Icon(
                        Icons.cancel_outlined,
                        size: 14,
                        color: AppTheme.errorColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Declined · ${shortDate(when)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.errorColor,
                        ),
                      ),
                    ],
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
