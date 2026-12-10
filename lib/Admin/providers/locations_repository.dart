import 'package:firebase_database/firebase_database.dart';

/// Reads the `locations` table. Locations almost never change, so the
/// table is downloaded ONCE and kept in memory: the offline catalog
/// (codes) and the Reports page (warehouse / rack / shelf) both use the
/// same copy. Pass `refresh: true` to download it again.
class LocationsRepository {
  final DatabaseReference _locationsRef = FirebaseDatabase.instance.ref(
    'locations',
  );

  /// Returns true if [locationCode] (e.g. "WH1-A1-02") exists in `locations`.
  Future<bool> locationExists(String locationCode) async {
    final snap = await _locationsRef
        .orderByChild('Location Code')
        .equalTo(locationCode)
        .limitToFirst(1)
        .get();
    return snap.exists;
  }

  // ---------------- the one shared copy of the table ----------------

  List<Map>? _rows; // every row of the table (null = not downloaded yet)
  Future<List<Map>>? _loading; // a download that is running right now

  /// The rows of the table. Uses the copy in memory unless [refresh] is
  /// true. Two callers at the same moment share ONE download.
  Future<List<Map>> _loadRows({bool refresh = false}) {
    final rows = _rows;
    if (rows != null && !refresh) return Future.value(rows);
    return _loading ??= _download().whenComplete(() => _loading = null);
  }

  Future<List<Map>> _download() async {
    final snap = await _locationsRef.get();
    // Firebase returns a List when keys are 0,1,2... and a Map otherwise.
    final raw = snap.value;
    final Iterable all = raw is Map
        ? raw.values
        : raw is List
        ? raw
        : const [];
    return _rows = [
      for (final row in all)
        if (row is Map) row,
    ];
  }

  // ---------------- what the app asks for ----------------

  /// Every `Location Code` in the table (used by the offline copy).
  Future<List<String>> loadCodes({bool refresh = false}) async {
    final rows = await _loadRows(refresh: refresh);
    return [
      for (final row in rows)
        if (row['Location Code'] != null)
          '${row['Location Code']}'.trim().toUpperCase(),
    ];
  }

  List<List<String>>? _parts;

  /// The result of the last [loadParts] (null until the first read).
  List<List<String>>? get cachedParts => _parts;

  /// Every location as [warehouse, rack, shelf] (upper-case).
  /// Each row has: Location Code, Rack, Shelf No, Warehouse.
  Future<List<List<String>>> loadParts({bool refresh = false}) async {
    final rows = await _loadRows(refresh: refresh);
    final result = <List<String>>[];

    for (final row in rows) {
      final fromCode = _splitCode('${row['Location Code'] ?? ''}');

      String pick(String field, int i) {
        var v = '${row[field] ?? ''}'.trim().toUpperCase();
        // "Shelf No" is sometimes a number (7) and sometimes text ("07")
        // in the import -> always 2 digits, so 7 and "07" are the same.
        if (field == 'Shelf No' && int.tryParse(v) != null) {
          v = v.padLeft(2, '0');
        }
        return v.isNotEmpty ? v : fromCode[i]; // fall back to the code
      }

      result.add([pick('Warehouse', 0), pick('Rack', 1), pick('Shelf No', 2)]);
    }
    return _parts = result;
  }

  /// "WH1-A1-01" (or "WH1 / A1 / 01") -> [WH1, A1, 01]. Always 3 items.
  static List<String> _splitCode(String code) {
    final parts = code
        .trim()
        .split(RegExp(r'[\s/\-]+'))
        .where((p) => p.isNotEmpty)
        .map((p) => p.toUpperCase())
        .toList();
    return [for (var i = 0; i < 3; i++) i < parts.length ? parts[i] : ''];
  }
}
