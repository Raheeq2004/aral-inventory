import 'dart:async';
import 'dart:convert';

import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/providers/items_repository.dart';
import 'package:aral_project/Admin/providers/locations_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OfflineCatalog {
  OfflineCatalog({
    required ItemsRepository itemsRepo,
    required LocationsRepository locationsRepo,
  }) : _itemsRepo = itemsRepo,
       _locationsRepo = locationsRepo;

  final ItemsRepository _itemsRepo;
  final LocationsRepository _locationsRepo;

  static const String _itemsKey = 'catalog_items_v1';
  static const String _locationsKey = 'catalog_locations_v1';
  static const String _savedAtKey = 'catalog_saved_at_v1';

  /// A copy younger than this is not downloaded again.
  static const Duration maxAge = Duration(hours: 1);

  List<ItemRow> _all = const [];
  Map<int, ItemRow> _byId = const {};
  Map<String, List<ItemRow>> _byCode = const {};
  Set<String> _locations = const {};
  DateTime? _savedAt;

  Future<void>? _loading;
  Future<void>? _refreshing;

  /// true once we hold a usable copy (items AND locations).
  bool get isReady => _all.isNotEmpty && _locations.isNotEmpty;

  /// When the copy was downloaded (null = never).
  DateTime? get savedAt => _savedAt;

  // ---------------- lookups (all in memory = instant) ----------------

  /// The item with this `id` (the number in "ITM-1201").
  ItemRow? byId(int id) => _byId[id];

  /// All rows of an item code (one per length). [code] in capitals.
  List<ItemRow> byCode(String code) =>
      _byCode[code.trim().toUpperCase()] ?? const [];

  /// Is this shelf code (e.g. "WH1-B3-02") in the `locations` table?
  bool hasLocation(String code) =>
      _locations.contains(code.trim().toUpperCase());

  // ---------------- loading / refreshing ----------------

  /// Reads the saved copy from the phone. Safe to call many times: the
  /// work is done once, everybody gets the same answer.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawItems = prefs.getString(_itemsKey);
      final rawLocations = prefs.getString(_locationsKey);
      final rawAt = prefs.getString(_savedAtKey);
      if (rawItems == null || rawLocations == null || rawAt == null) return;

      final rows = (jsonDecode(rawItems) as List).map((e) {
        final m = e as Map;
        return ItemRow(
          key: m['k'] as String,
          data: Map<String, dynamic>.from(m['d'] as Map),
        );
      }).toList();
      final codes = (jsonDecode(rawLocations) as List).cast<String>();

      _index(rows, codes);
      _savedAt = DateTime.tryParse(rawAt);
    } catch (e) {
      debugPrint('OfflineCatalog: could not read the saved copy: $e');
    }
  }

  /// Downloads a fresh copy if we have none, or it is older than [maxAge].
  /// Does nothing (quietly) when offline. [force] = download anyway.
  Future<void> refreshIfStale({bool force = false}) {
    // already running → wait for that one instead of starting a second
    return _refreshing ??= _refresh(force).whenComplete(() {
      _refreshing = null;
    });
  }

  Future<void> _refresh(bool force) async {
    await load();
    final age = _savedAt == null ? null : DateTime.now().difference(_savedAt!);
    if (!force && isReady && age != null && age < maxAge) return;

    try {
      final rows = await _itemsRepo.loadAll().timeout(
        const Duration(seconds: 45),
      );
      final codes = await _locationsRepo.loadCodes().timeout(
        const Duration(seconds: 30),
      );
      // an empty answer looks like a mistake: keep the copy we already have
      if (rows.isEmpty) return;

      _index(rows, codes);
      _savedAt = DateTime.now();
      await _save();
    } catch (e) {
      // offline / slow server: the old copy (if any) stays in use
      debugPrint('OfflineCatalog: refresh failed: $e');
    }
  }

  void _index(List<ItemRow> rows, Iterable<String> locationCodes) {
    final byId = <int, ItemRow>{};
    final byCode = <String, List<ItemRow>>{};
    for (final r in rows) {
      // key = id - 1 is our rule, so a row without an id still has one
      final id = r.id ?? ((int.tryParse(r.key) ?? -1) + 1);
      if (id >= 1) byId[id] = r;
      (byCode[r.code.toUpperCase()] ??= <ItemRow>[]).add(r);
    }
    _all = rows;
    _byId = byId;
    _byCode = byCode;
    _locations = {for (final c in locationCodes) c.trim().toUpperCase()};
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _itemsKey,
        jsonEncode([
          for (final r in _all) {'k': r.key, 'd': r.data},
        ]),
      );
      await prefs.setString(_locationsKey, jsonEncode(_locations.toList()));
      // written LAST: a half-finished save never looks "fresh"
      await prefs.setString(_savedAtKey, _savedAt!.toIso8601String());
    } catch (e) {
      // e.g. browser storage full: the copy still works until the app closes
      debugPrint('OfflineCatalog: could not save the copy: $e');
    }
  }
}
