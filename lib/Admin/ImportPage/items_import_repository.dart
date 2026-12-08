import 'package:aral_project/Admin/ImportPage/import_checker.dart';
import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:firebase_database/firebase_database.dart';

// ─────────────────────────────────────────────────────────────────────────
// STEP 2b of the Import page: SAVE the new items in Firebase.
//
// Our rules (same as the rest of the app):
//   • a new item gets id = (biggest id in the database) + 1, then +2, ...
//   • it is stored at  items/<id - 1>   (items/0 holds id 1)
//   • all new items are written in ONE multi-path update:
//     either every item is saved, or none (Firebase does it as one unit).
// ─────────────────────────────────────────────────────────────────────────

/// What the Import page shows after saving: "45 items added, IDs 1201 to 1245".
class ImportSaveResult {
  const ImportSaveResult({
    required this.firstId,
    required this.lastId,
    required this.count,
  });

  final int firstId;
  final int lastId;
  final int count;
}

class ItemsImportRepository {
  // The optional parameter lets a test give a fake database later.
  // `database ?? FirebaseDatabase.instance` = "use the one given, otherwise
  // the real one".
  ItemsImportRepository({FirebaseDatabase? database})
    : _db = database ?? FirebaseDatabase.instance;

  final FirebaseDatabase _db;

  /// All items whose `Item Code` is exactly [code] (the code must already be
  /// in the same form it is saved in: UPPER case, no spaces).
  ///
  /// This is a QUERY, not "download everything": Firebase returns only the
  /// rows with that code. It is fastest when the rules have
  /// `".indexOn": ["Item Code"]` under `items`; without that index it still
  /// works (Firebase just prints a warning and does the filtering slower).
  Future<List<ItemRow>> findByCode(String code) async {
    final snap = await _db
        .ref('items')
        .orderByChild('Item Code')
        .equalTo(code)
        .get()
        .timeout(const Duration(seconds: 20));

    final rows = <ItemRow>[];
    // `children` = every row the query matched (empty when none matched).
    for (final child in snap.children) {
      final value = child.value;
      if (child.key != null && value is Map) {
        rows.add(
          ItemRow(key: child.key!, data: Map<String, dynamic>.from(value)),
        );
      }
    }
    return rows;
  }

  /// The next free id: the biggest id among [existing], plus one.
  /// (`static` = a function that belongs to the class, no object needed.)
  static int nextIdAfter(List<ItemRow> existing) {
    var biggest = 0;
    for (final row in existing) {
      final id = row.id; // int? → may be null
      if (id != null && id > biggest) biggest = id;
    }
    return biggest + 1;
  }

  /// Saves [newRows] (the rows the checker marked New).
  ///
  /// [freshExisting] must be a table read from Firebase RIGHT NOW (not an
  /// old copy): another admin may have added items a minute ago, and we must
  /// not reuse their ids.
  Future<ImportSaveResult> saveNew(
    List<ImportRow> newRows,
    List<ItemRow> freshExisting,
  ) async {
    if (newRows.isEmpty) {
      throw StateError('There are no new items to save.');
    }

    // The Firebase keys that are already used.
    final usedKeys = <String>{for (final r in freshExisting) r.key};

    var id = nextIdAfter(freshExisting);
    final firstId = id;

    // path → value. A path like "items/1200" means "write this item here".
    final updates = <String, Object?>{};
    for (final row in newRows) {
      final key = '${id - 1}';

      // SAFETY: never overwrite an item that is already there.
      if (usedKeys.contains(key)) {
        throw StateError(
          'items/$key is already used, so nothing was saved. '
          'Reload the page and try again.',
        );
      }

      updates['items/$key'] = row.toDbMap(id);
      id++;
    }

    // ONE update on the root = all paths together (atomic).
    // `.timeout` → give up after 30 s instead of waiting forever.
    await _db.ref().update(updates).timeout(const Duration(seconds: 30));

    return ImportSaveResult(
      firstId: firstId,
      lastId: id - 1,
      count: newRows.length,
    );
  }
}