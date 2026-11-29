import 'package:aral_project/Admin/Models/item_row.dart';

/// The 3 states a saved transaction can be in.
enum SyncStatus { pending, synced, failed }

class PendingTransaction {
  const PendingTransaction({
    required this.id,
    required this.itemName,
    required this.direction, // 'IN' or 'OUT'
    required this.quantity,
    required this.location, // already formatted, e.g. "WH1 / B3 / S2"
    required this.savedAt,
    this.status = SyncStatus.pending,
    this.syncedAt,
    this.error,
    this.item,
    this.type,
  });

  final String id;
  final String itemName;
  final String direction;
  final int quantity;
  final String location;
  final DateTime savedAt;
  final SyncStatus status;
  final DateTime? syncedAt;
  final String? error; // only used when status == failed

  /// What the real send needs (TransactionData.createTransaction):
  /// the full item row and the transaction type the worker picked.
  final ItemRow? item;
  final String? type;

  PendingTransaction copyWith({
    SyncStatus? status,
    DateTime? syncedAt,
    String? error,
  }) {
    final s = status ?? this.status;
    return PendingTransaction(
      id: id,
      itemName: itemName,
      direction: direction,
      quantity: quantity,
      location: location,
      savedAt: savedAt,
      status: s,
      syncedAt: syncedAt ?? this.syncedAt,
      // the error text only lives while the row is "failed"
      error: s == SyncStatus.failed ? (error ?? this.error) : null,
      item: item,
      type: type,
    );
  }

  // ---------------- saving to / loading from the phone ----------------

  Map<String, dynamic> toJson() => {
    'id': id,
    'itemName': itemName,
    'direction': direction,
    'quantity': quantity,
    'location': location,
    'savedAt': savedAt.toIso8601String(),
    'status': status.name,
    'syncedAt': syncedAt?.toIso8601String(),
    'error': error,
    'type': type,
    // a synced row is only history: the full item row is not needed any
    // more, so we don't store it (keeps the saved data small)
    'item': (item == null || status == SyncStatus.synced)
        ? null
        : {'key': item!.key, 'data': item!.data},
  };

  factory PendingTransaction.fromJson(Map<String, dynamic> j) {
    final rawItem = j['item'] as Map?;
    final syncedAt = j['syncedAt'] as String?;
    return PendingTransaction(
      id: j['id'] as String,
      itemName: j['itemName'] as String,
      direction: j['direction'] as String,
      quantity: (j['quantity'] as num).toInt(),
      location: j['location'] as String,
      savedAt: DateTime.parse(j['savedAt'] as String),
      status: SyncStatus.values.firstWhere(
        (s) => s.name == j['status'],
        orElse: () => SyncStatus.pending,
      ),
      syncedAt: syncedAt == null ? null : DateTime.parse(syncedAt),
      error: j['error'] as String?,
      type: j['type'] as String?,
      item: rawItem == null
          ? null
          : ItemRow(
              key: rawItem['key'] as String,
              data: Map<String, dynamic>.from(rawItem['data'] as Map),
            ),
    );
  }
}
