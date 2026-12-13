/// Every (key, row) inside a Firebase value (fix 3.7: one copy for the app).
///
/// Firebase gives back a table in one of two shapes:
///   • a Map  when the keys are text, e.g. ``users/<uid>``
///   • a List when the keys are 0, 1, 2… e.g. items/0, items/1
///     (with `null` holes where a row was deleted)
/// This handles both, and skips anything that is not a row (a Map).
///
///   for (final e in rowsOf(snap.value)) { e.key; e.value; }
///
/// `sync*` + `yield` = a function that hands back the rows one by one.
Iterable<MapEntry<String, Map<dynamic, dynamic>>> rowsOf(Object? raw) sync* {
  if (raw is Map) {
    for (final e in raw.entries) {
      final value = e.value;
      if (value is Map) yield MapEntry('${e.key}', value);
    }
  } else if (raw is List) {
    for (var i = 0; i < raw.length; i++) {
      final value = raw[i];
      if (value is Map) yield MapEntry('$i', value);
    }
  }
}
