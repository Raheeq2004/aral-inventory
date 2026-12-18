import 'package:aral_project/Admin/ImportPage/location_import_checker.dart';
import 'package:aral_project/Admin/providers/firebase_rows.dart';
import 'package:firebase_database/firebase_database.dart';

// ─────────────────────────────────────────────────────────────────────────
// SAVES the new shelves in Firebase (the twin of items_import_repository).
//
// Our rules (same as the rest of the app):
//   • a new shelf is stored at  locations/<key>  where key = (the biggest
//     number key in the table) + 1, then +2, ...
//   • all new shelves are written in ONE multi-path update:
//     either every shelf is saved, or none (Firebase does it as one unit).
//   • each row has the SAME field names as the rows that are already there:
//     Location Code, Warehouse, Rack, Shelf No.
// ─────────────────────────────────────────────────────────────────────────

/// What a fresh read of `locations` tells us.
///   codes   = every Location Code already in the table (CAPITALS)
///   nextKey = the first free key (0 for an empty table)
typedef LocationsNow = ({Set<String> codes, int nextKey});

class LocationsImportRepository {
  // The optional parameter lets a test give a fake database later.
  LocationsImportRepository({FirebaseDatabase? database})
    : _db = database ?? FirebaseDatabase.instance;

  final FirebaseDatabase _db;

  /// Reads the table RIGHT NOW (not an old copy): another admin may have
  /// added shelves a minute ago, and we must not reuse their keys.
  Future<LocationsNow> readNow() async {
    final snap = await _db.ref('locations').get();

    final codes = <String>{};
    var biggestKey = -1; // -1 + 1 = 0 → an empty table starts at locations/0

    // `rowsOf` gives (key, row) for a table stored as a list OR as a map.
    for (final entry in rowsOf(snap.value)) {
      final code = '${entry.value['Location Code'] ?? ''}'.trim().toUpperCase();
      if (code.isNotEmpty) codes.add(code);

      final key = int.tryParse(entry.key); // text keys are ignored here
      if (key != null && key > biggestKey) biggestKey = key;
    }
    return (codes: codes, nextKey: biggestKey + 1);
  }

  /// Saves [newRows] (the rows the checker marked New), starting at
  /// [firstKey]. Returns how many were saved.
  Future<int> saveNew(List<LocationRow> newRows, int firstKey) async {
    if (newRows.isEmpty) {
      throw StateError('There are no new shelves to save.');
    }

    // path → value. A path like "locations/931" means "write it here".
    final updates = <String, Object?>{};
    for (var i = 0; i < newRows.length; i++) {
      updates['locations/${firstKey + i}'] = newRows[i].toDbMap();
    }

    // ONE update on the root = all paths together (atomic).
    // `.timeout` → give up after 60 s instead of waiting forever
    // (a big file, like the 931 shelves of the manager, needs a bit more
    // time than a few items).
    await _db.ref().update(updates).timeout(const Duration(seconds: 60));
    return newRows.length;
  }
}