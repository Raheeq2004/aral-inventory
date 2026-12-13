Iterable<MapEntry<String, Map>> rowsOf(Object? raw) sync* {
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
