import 'package:aral_project/Admin/Models/transactions_model.dart';
import 'package:aral_project/Admin/TransactionDetailPage/transaction_detail.dart';
import 'package:aral_project/SharedComponents/direction_badge.dart';
import 'package:aral_project/SharedComponents/signed_quantity.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// One row of the Transactions list (a classic card):
///
///   [IN/OUT badge]  item code                 +151
///                   Location : WH1-A3-03      [box] Stock: 375
///                   4 Dec, 2026
///
/// WHAT CHANGED compared with the old card (the layout is the same):
///  * The round IN/OUT sign is the shared `DirectionBadge` (dark filled
///    circle = IN, outlined circle = OUT) instead of a green/red circle.
///  * The number is the shared `SignedQuantity`: only the number is green
///    (+) or red (−). A reversed transaction is grey with a line through.
///  * No raw `Colors.green` / `Colors.red` here any more: every colour
///    comes from `AppTheme`, so a theme change reaches this card too.
///  * The date no longer starts with a stray space.
class TransactionsCard extends StatelessWidget {
  final TransactionModel transaction;
  const TransactionsCard(this.transaction, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // The date line. A reversed transaction (cancelled) and its reversal
    // (the cancelling entry) get one small word, so the pair is easy to
    // recognise without any extra colour.
    final String date = DateFormat(
      'd MMM, yyyy',
    ).format(transaction.timestamp.toLocal());
    final String note = transaction.reversed
        ? ' · Reversed'
        : transaction.isReversal
        ? ' · Reversal'
        : '';

    return Card(
      margin: const EdgeInsets.symmetric(vertical: AppTheme.spaceXs),
      child: ListTile(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TransactionDetailPage(transaction: transaction),
          ),
        ),
        isThreeLine: true,
        // `Opacity` fades its child. A cancelled transaction is drawn
        // pale so it does not compete with the live ones.
        leading: Opacity(
          opacity: transaction.reversed ? 0.45 : 1,
          child: DirectionBadge(direction: transaction.direction),
        ),
        title: Text(transaction.itemCode),
        subtitle: Text('Location : ${transaction.locationCode}\n$date$note'),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SignedQuantity(
              direction: transaction.direction,
              quantity: transaction.quantity,
              reversed: transaction.reversed,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: AppTheme.spaceXs / 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.inventory_2_outlined,
                  size: AppTheme.iconSm,
                  color: AppTheme.textColorSecondary,
                ),
                const SizedBox(width: AppTheme.spaceXs),
                Text(
                  'Stock: ${transaction.stock}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: AppTheme.textColorSecondary,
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