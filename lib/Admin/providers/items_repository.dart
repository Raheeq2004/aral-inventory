import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/Models/transactions_model.dart';
import 'package:aral_project/Admin/providers/firebase_rows.dart';
import 'package:firebase_database/firebase_database.dart';

class ItemsRepository {
  final DatabaseReference _itemsRef = FirebaseDatabase.instance.ref('items');
  // WHOLE TABLE: the last download, shared by every screen.
  List<ItemRow>? _cache;
  DateTime? _cachedAt; // when that download happened
  Future<List<ItemRow>>? _loading; // a download running right now

  List<ItemRow>? get cachedAll => _cache;

  /// Reads the WHOLE `items` table (ONE read) and keeps it in [cachedAll].
  ///
  /// [maxAge] = "a copy younger than this is fine": the copy in memory is
  /// reused instead of downloading again. Leave it out (the default) to
  /// always download, because `Stock` changes all the time.
  /// Two callers at the same moment share ONE download.
  Future<List<ItemRow>> loadAll({Duration? maxAge}) {
    final cache = _cache;
    final at = _cachedAt;
    if (maxAge != null &&
        cache != null &&
        at != null &&
        DateTime.now().difference(at) < maxAge) {
      return Future.value(cache);
    }
    return _loading ??= _download().whenComplete(() => _loading = null);
  }

  Future<List<ItemRow>> _download() async {
    final snap = await _itemsRef.get();
    final rows = [
      for (final e in rowsOf(snap.value))
        ItemRow(key: e.key, data: Map<String, dynamic>.from(e.value)),
    ];
    _cachedAt = DateTime.now();
    return _cache = rows;
  }

  /// The item with [itemId]: ONE direct read of `items/(itemId - 1)`
  /// (our rule: items/0 holds id 1).
  ///
  /// [search] = what to do if that row is missing or holds another id:
  ///   false (the QR scan) → return null = "not registered". A wrong label
  ///         (e.g. ITM-999999) stays fast: one tiny read, no search.
  ///   true  (old transactions) → search the table by id (slower, but
  ///         finds rows saved before the key rule existed).
  ///
  /// Fix 3.6: this replaces itemById + itemByIdDirect (they read the same key).
  Future<ItemRow?> itemById(int itemId, {bool search = false}) async {
    final key = '${itemId - 1}';
    final snap = await _itemsRef.child(key).get();
    // `is Map` = a real row (not missing / unexpected data)
    if (snap.exists && snap.value is Map) {
      final data = Map<String, dynamic>.from(snap.value as Map);
      // Safety: the row at this key must really be this id.
      if ((data['id'] as num?)?.toInt() == itemId) {
        return ItemRow(key: key, data: data);
      }
    }
    if (!search) return null;

    final found = await _itemsRef
        .orderByChild('id')
        .equalTo(itemId)
        .limitToFirst(1)
        .get();
    for (final child in found.children) {
      if (child.value is Map) {
        return ItemRow(
          key: child.key!,
          data: Map<String, dynamic>.from(child.value as Map),
        );
      }
    }
    return null;
  }

  /// ALL rows of [itemCode] (one row per LENGTH).
  ///
  /// The same code can exist at several lengths (e.g. 1BMBM010-AR801 at
  /// 5 m, 6 m and 7 m), so every match is returned:
  ///   0 rows → not found · 1 row → done · 2+ rows → ask "which length?"
  /// Indexed search (".indexOn": ["Item Code"]) → only the matches are sent.
  ///
  /// Used by the scanner ("Enter manually"), the Import page (reprint
  /// labels) and [findItem]: ONE copy of this query in the whole app.
  Future<List<ItemRow>> findAllByCode(String itemCode) async {
    final snap = await _itemsRef
        .orderByChild('Item Code')
        .equalTo(itemCode)
        .get();
    return [
      for (final child in snap.children)
        if (child.value is Map)
          ItemRow(
            key: child.key!,
            data: Map<String, dynamic>.from(child.value as Map),
          ),
    ];
  }

  /// The row of [itemCode] at [length] (for old transactions without an id).
  /// If no length was saved (0) and the code has only one row, that row.
  Future<ItemRow?> findItem(String itemCode, double length) async {
    final rows = await findAllByCode(itemCode);
    for (final r in rows) {
      if ((r.length - length).abs() < 0.001) return r;
    }
    return (length <= 0 && rows.length == 1) ? rows.first : null;
  }

  // Resolves the item row for a given [tx] (by itemId first, otherwise code + length).
  Future<ItemRow?> itemFor(TransactionModel tx) {
    if (tx.itemId != null) return itemById(tx.itemId!, search: true);
    return findItem(tx.itemCode, tx.length);
  }

  // Same as [itemFor], but throws if the item row does not exist.
  Future<ItemRow> requireItem(TransactionModel tx) async {
    final row = await itemFor(tx);
    if (row == null) {
      throw StateError('Item ${tx.itemId ?? tx.itemCode} not found');
    }
    return row;
  }
}
