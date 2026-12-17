import 'dart:async';

import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/SharedComponents/app_messages.dart';
import 'package:aral_project/StockKeeper/models/pending_transaction.dart';
import 'package:aral_project/StockKeeper/providers/pending_sync_provider.dart';

/// THE one place where a worker's saved transaction is sent to Firebase.
///
/// Both paths use it:
///   * online save  → quantity_page.dart calls it straight away
///   * offline save → PendingSyncProvider calls it later (see [makePusher])
///
/// So the worker id, the transaction type and the `clientId` (which stops
/// a retry from saving the same transaction twice) are set in ONE place.
///
/// Returns the new transaction id ("tx_015"). Throws:
///   * [InsufficientStockException] → not enough stock (refused for good)
///   * [TimeoutException]           → no answer within 20 s
///   * [StateError]                 → the saved item data is missing
///   * anything else                → connection / server problem
Future<String> sendTransaction({
  required TransactionData txData,
  required StaffAuthService auth,
  required PendingTransaction t,
}) {
  final item = t.item;
  if (item == null) {
    throw StateError('Missing item data');
  }
  return txData
      .createTransaction(
        item: item,
        locationCode: t.location,
        direction: t.direction,
        quantity: t.quantity,
        stockKeeperId: auth.currentUser?.uid ?? 'StockKeeper',
        type: t.type,
        timestamp: t.savedAt,
        clientId: t.id,
      )
      .timeout(const Duration(seconds: 20));
}

/// The pusher for [PendingSyncProvider]: the same [sendTransaction], with
/// every error turned into the short text shown in the Pending list.
/// null = success.
PendingPusher makePusher(TransactionData txData, StaffAuthService auth) {
  return (t) async {
    try {
      await sendTransaction(txData: txData, auth: auth, t: t);
      return null;
    } on InsufficientStockException catch (e) {
      return Msg.syncNotEnoughStock(
        available: e.available,
        requested: e.requested,
      );
    } on TimeoutException {
      return Msg.syncTimeout;
    } on StateError {
      // "Missing item data" (the saved copy has no item).
      return Msg.syncMissingItem;
    } catch (_) {
      return Msg.syncCannotReach;
    }
  };
}
