import 'dart:async';

import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/Admin/Models/transaction_filters.dart';
import 'package:aral_project/Admin/Models/transaction_types.dart';
import 'package:aral_project/Admin/Models/transactions_model.dart';
import 'package:aral_project/Admin/ReportsPage/report_filters.dart';
import 'package:aral_project/Admin/providers/firebase_rows.dart';
import 'package:aral_project/Admin/providers/items_repository.dart';
import 'package:aral_project/Admin/providers/locations_repository.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

/// Holds every transaction for the admin screens, and does every write
/// that changes a transaction (create, edit, reverse).
///
/// Safety rules used by every write:
/// - The stock is checked AND changed in one step on the server
///   ([_changeStock]), so two phones can never push it below zero.
/// - Transaction numbers come from one shared counter
///   ([_nextTransactionId]), so two phones never get the same number.
/// - If the transaction itself fails to save after the stock was changed,
///   the stock is put back.
class TransactionData extends ChangeNotifier {
  TransactionData({
    ItemsRepository? itemsRepo,
    LocationsRepository? locationsRepo,
  }) : _itemsRepo = itemsRepo ?? ItemsRepository(),
       _locationsRepo = locationsRepo ?? LocationsRepository();

  final ItemsRepository _itemsRepo;
  final LocationsRepository _locationsRepo;

  /// Every transaction, unfiltered. Screens normally read [transactions].
  List<TransactionModel> transactionDataList = [];
  bool isLoading = false;
  bool loadFailed = false;

  // Search and the APPLIED filters (fix 3.2: one object, not six fields).
  String _searchQuery = '';
  TransactionFilters _filters = TransactionFilters.none;

  Future<ItemRow?> itemFor(TransactionModel tx) => _itemsRepo.itemFor(tx);
  Future<bool> locationExists(String locationCode) =>
      _locationsRepo.locationExists(locationCode);

  // ===================================================================
  // FILTERED LIST (fix 2.2)
  // ===================================================================

  /// The filtered + sorted list. Worked out once per change, then reused.
  List<TransactionModel>? _filtered;

  List<TransactionModel> get transactions => _filtered ??= _applyFilters();

  /// Clears the saved result whenever the data, search or filters change,
  /// so the next read works it out again.
  ///
  /// RULE: never change [transactionDataList] or a filter without calling
  /// notifyListeners() after it.
  @override
  void notifyListeners() {
    _filtered = null;
    super.notifyListeners();
  }

  List<TransactionModel> _applyFilters() {
    final f = _filters;
    var list = List<TransactionModel>.from(transactionDataList);

    if (_searchQuery.isNotEmpty) {
      list = list.where((tx) {
        return tx.itemName.toLowerCase().contains(_searchQuery) ||
            tx.itemCode.toLowerCase().contains(_searchQuery) ||
            tx.stockKeeperId.toLowerCase().contains(_searchQuery);
      }).toList();
    }

    if (f.warehouse != null) {
      list = list
          .where((tx) => tx.locationCode.toUpperCase().startsWith(f.warehouse!))
          .toList();
    }

    if (f.movement != null) {
      final selected = f.movement!.toLowerCase();
      list = list.where((tx) {
        final direction = tx.direction.toLowerCase();
        if (selected.contains('in')) {
          return direction == 'in' || direction.contains('received');
        } else if (selected.contains('out')) {
          return direction == 'out' || direction.contains('issued');
        }
        return direction.contains(selected);
      }).toList();
    }

    final period = f.date;
    if (period != null) {
      final now = DateTime.now();
      final yesterday = now.subtract(const Duration(days: 1));
      final lastMonth = DateTime(now.year, now.month - 1);
      bool sameDay(DateTime a, DateTime b) =>
          a.year == b.year && a.month == b.month && a.day == b.day;

      list = list.where((tx) {
        // Timestamps are saved in UTC: compare in the phone's own time,
        // or a scan at 01:00 Amman time would count as "yesterday".
        final t = tx.timestamp.toLocal();
        switch (period) {
          case ReportPeriod.today:
            return sameDay(t, now);
          case ReportPeriod.yesterday:
            return sameDay(t, yesterday);
          case ReportPeriod.last7Days:
            final days = now.difference(t).inDays;
            return days >= 0 && days < 7;
          case ReportPeriod.thisMonth:
            return t.year == now.year && t.month == now.month;
          case ReportPeriod.lastMonth:
            return t.year == lastMonth.year && t.month == lastMonth.month;
          case ReportPeriod.custom:
            final range = f.customRange;
            if (range == null) return true;
            final start = DateTime(
              range.start.year,
              range.start.month,
              range.start.day,
            );
            // the whole last day counts: up to (not including) the next midnight
            final end = DateTime(
              range.end.year,
              range.end.month,
              range.end.day,
            ).add(const Duration(days: 1));
            return !t.isBefore(start) && t.isBefore(end);
        }
      }).toList();
    }

    if (f.length != null) {
      list = list.where((tx) => tx.length == f.length).toList();
    }

    // No sort chosen = newest first (the newest transaction on top,
    // the oldest at the bottom). Firebase sends them in key order, which
    // is not always the time order.
    switch (f.sort) {
      case TransactionSort.newest || null:
        list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      case TransactionSort.oldest:
        list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      case TransactionSort.largestQuantity:
        list.sort((a, b) => b.quantity.compareTo(a.quantity));
    }

    return list;
  }

  void setSearchQuery(String query) {
    _searchQuery = query.toLowerCase().trim();
    notifyListeners();
  }

  /// Applies the filters from the sheet (or [TransactionFilters.none]).
  void setFilters(TransactionFilters filters) {
    _filters = filters;
    notifyListeners();
    // A custom range older than what is loaded → fetch from its first day
    // (fix 2.6). The list fills in by itself when the download finishes.
    final start = filters.customRange?.start;
    if (start != null) unawaited(loadSince(start));
  }

  // ===================================================================
  // LOADING
  // ===================================================================

  // Fix 2.6: the app no longer downloads EVERY transaction ever made when
  // the admin opens it. It loads the last [recentWindow] (90 days), and
  // older ones only when a screen needs them:
  //   • a custom date range that starts earlier (Transactions filter)
  //   • a report for an older period / "stock as of" an older date
  //   • the Staff page (its totals count everything)
  //   • the "Show older transactions" button at the end of the list
  // Firebase finds them fast with ".indexOn": ["timestamp"] in the rules.

  /// How far back the first load goes.
  static const Duration recentWindow = Duration(days: 90);

  /// The oldest day that is loaded. null = EVERYTHING is loaded.
  DateTime? _loadedSince;
  bool _windowSet = false; // false until the first load picks the window

  /// The oldest day in memory (null = all history is loaded).
  DateTime? get loadedSince => _windowSet ? _loadedSince : null;

  /// true = there may be older transactions that are not loaded yet.
  bool get hasOlder => _windowSet && _loadedSince != null;

  /// Loads (or reloads) the transactions of the current window.
  /// The first call sets the window to the last 90 days.
  Future<void> getTransactions() {
    if (!_windowSet) {
      _windowSet = true;
      _loadedSince = _startOfDay(DateTime.now().subtract(recentWindow));
    }
    return _load(_loadedSince);
  }

  /// Makes sure everything from [from] until now is loaded.
  /// [from] = null → load ALL history. Does nothing if it is already there.
  Future<void> loadSince(DateTime? from) async {
    if (_windowSet && _loadedSince == null) return; // all already loaded
    final current = _loadedSince;
    if (from != null && current != null && !from.isBefore(current)) return;
    _windowSet = true;
    _loadedSince = from == null ? null : _startOfDay(from);
    await _load(_loadedSince);
  }

  /// Every transaction ever made (Staff totals, "Show older" button).
  Future<void> loadAll() => loadSince(null);

  static DateTime _startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

  // Loads run one after another (never two at once), so an older,
  // slower answer can never overwrite a newer one.
  Future<void> _queue = Future.value();
  Future<void> _load(DateTime? since) {
    // true at once (not only when the download really starts), so a
    // screen asking right now knows the numbers are not complete yet.
    isLoading = true;
    return _queue = _queue.then((_) => _fetch(since));
  }

  Future<void> _fetch(DateTime? since) async {
    isLoading = true;
    loadFailed = false;
    notifyListeners();
    try {
      // Timestamps are saved as UTC ISO text ("2026-12-09T17:51:00.000Z"),
      // which sorts in time order, so startAt = "from this moment on".
      Query query = FirebaseDatabase.instance.ref('transactions');
      if (since != null) {
        query = query
            .orderByChild('timestamp')
            .startAt(since.toUtc().toIso8601String());
      }
      final snapshot = await query.get();

      // Build the new list on the side, then swap it in, so the screen
      // never shows a half-loaded list. An empty node gives an empty list.
      final loaded = [
        for (final e in rowsOf(snapshot.value))
          TransactionModel.fromMap(Map<String, dynamic>.from(e.value), e.key),
      ];
      transactionDataList = loaded;

      if (loaded.isNotEmpty) await _attachItemDetails();
    } catch (e) {
      loadFailed = true;
      debugPrint('TransactionData: failed to load transactions: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Adds item details (code, length, colour, stock) to every transaction.
  /// ONE read of the whole items table instead of one read per item
  /// (fix 2.3). If it fails, the transactions still show without extras.
  Future<void> _attachItemDetails() async {
    final List<ItemRow> all;
    try {
      all = await _itemsRepo.loadAll();
    } catch (_) {
      return;
    }

    // Look-up table: item id → its row.
    final byId = <int, ItemRow>{
      for (final r in all)
        if (r.id != null) r.id!: r,
    };

    transactionDataList = transactionDataList.map((t) {
      final row = t.itemId == null ? null : byId[t.itemId];
      if (row == null) return t;
      return t.copyWith(
        itemCode: row.code,
        length: row.length,
        sw: row.sw,
        color: row.color,
        uomCode: row.uomCode,
        stock: row.quantity,
      );
    }).toList();
  }

  // ===================================================================
  // SMALL HELPERS
  // ===================================================================

  /// Any spelling of the direction → exactly 'IN' or 'OUT'.
  static String _normalizeDirection(String direction) =>
      direction.trim().toUpperCase() == 'OUT' ? 'OUT' : 'IN';

  /// 'tx_015' → 15
  static int _numberOf(String transactionId) =>
      int.parse(transactionId.substring(3));

  /// Updates the "In stock" number on every transaction of this item.
  void _syncItemStockInList({required int? itemId, required int newStock}) {
    if (itemId == null) return;
    transactionDataList = transactionDataList.map((t) {
      return t.itemId == itemId ? t.copyWith(stock: newStock) : t;
    }).toList();
  }

  /// Changes the stock of [row] by [delta] in one safe step (fix 1.4).
  /// Returns the new stock. Throws [InsufficientStockException] if there
  /// is not enough.
  Future<int> _changeStock(ItemRow row, int delta, String itemCode) async {
    final ref = FirebaseDatabase.instance.ref(
      'items/${row.key}/${ItemRow.stockField}',
    );
    int available = 0;

    final result = await ref.runTransaction((current) {
      // Firebase may call this first with null before it has the real
      // value. Returning null tells it "try again with the server value".
      if (current == null) return Transaction.success(null);
      available = (current as num).toInt();
      if (available + delta < 0) return Transaction.abort();
      return Transaction.success(available + delta);
    });

    final value = result.snapshot.value;
    if (!result.committed || (value == null && delta < 0)) {
      throw InsufficientStockException(
        'Insufficient stock for $itemCode. '
        'Available: $available, required: ${-delta}',
        available: available,
        requested: -delta,
      );
    }
    if (value == null) {
      // The item had no Stock field yet: start it at this amount.
      await ref.set(delta);
      return delta;
    }
    return (value as num).toInt();
  }

  /// Adds the Total Weight change for [delta] pieces to [changes].
  /// (The stock itself is changed by [_changeStock].)
  void _addWeightUpdate({
    required Map<String, Object?> changes,
    required ItemRow itemRow,
    required int delta,
  }) {
    if (delta == 0) return;
    if (itemRow.data.containsKey('Total Weight')) {
      final weightDelta = delta * itemRow.length * itemRow.sw;
      changes['items/${itemRow.key}/Total Weight'] = ServerValue.increment(
        weightDelta,
      );
    }
  }

  /// Gives the next transaction number. Safe when many phones save at once
  /// (fix 1.2).
  Future<String> _nextTransactionId() async {
    final result = await FirebaseDatabase.instance
        .ref('counters/transactions')
        .runTransaction((current) {
          final n = (current as num?)?.toInt() ?? 0;
          return Transaction.success(n + 1);
        });
    if (!result.committed) {
      throw StateError('Could not get a transaction number. Try again.');
    }
    final n = (result.snapshot.value as num).toInt();
    return 'tx_${n.toString().padLeft(3, '0')}';
  }

  String _resolveMenuLabel(
    String? rawType,
    String direction, {
    bool includeRetired = false,
  }) {
    final candidate = (rawType ?? '').trim();
    final pool = includeRetired
        ? [
            ...typesFor(direction),
            ...kRetiredTypes.where((t) => t.direction == direction),
          ]
        : typesFor(direction);

       for (final t in pool) {
      if (t.display == candidate ||
          t.label == candidate ||
          t.code == candidate) {
        return t.display;
      }
    }
    if (candidate == kReversalType.display ||
        candidate == kReversalType.code) {
      return kReversalType.display;
    }

    final fallbackCode = defaultTypeFor(direction);
    return typeByCode(fallbackCode)?.display ?? fallbackCode;
  }

  // ===================================================================
  // CREATE (worker save)
  // ===================================================================

  Future<String> createTransaction({
    required ItemRow item,
    required String locationCode,
    required String direction,
    required int quantity,
    required String stockKeeperId,
    String? type,
    DateTime? timestamp,
    String? clientId,
  }) async {
    final root = FirebaseDatabase.instance.ref();

    // Fix 1.3: already saved by an earlier try? Then don't save it again.
    if (clientId != null) {
      final done = await root.child('syncedClients/$clientId').get();
      if (done.exists) return done.value! as String;
    }

    final normalizedDir = _normalizeDirection(direction);
    final stockDelta = normalizedDir == 'IN' ? quantity : -quantity;
    final resolvedType = _resolveMenuLabel(type, normalizedDir);
    final normalizedLocation = locationCode.trim().toUpperCase();

    final row = await _itemsRepo.requireItem(
      TransactionModel(
        transactionId: '',
        numericId: 0,
        itemId: item.id,
        locationCode: normalizedLocation,
        quantity: quantity,
        direction: normalizedDir,
        type: resolvedType,
        stockKeeperId: stockKeeperId,
        timestamp: DateTime.now(),
        itemCode: item.code,
        itemName: item.code,
        uomCode: item.uomCode,
        color: item.color,
        length: item.length,
        sw: item.sw,
        totalWeight: item.totalWeightKg,
        stock: item.quantity,
      ),
    );

    // Fix 1.4: check and change the stock in ONE safe step.
    final resultingQuantity = await _changeStock(row, stockDelta, item.code);

    try {
      final now = timestamp ?? DateTime.now();
      final newId = await _nextTransactionId();
      final resolvedItemId = item.id ?? (row.data['id'] as num?)?.toInt();

      final tx = TransactionModel(
        transactionId: newId,
        numericId: _numberOf(newId),
        itemId: resolvedItemId,
        locationCode: normalizedLocation,
        quantity: quantity,
        direction: normalizedDir,
        type: resolvedType,
        stockKeeperId: stockKeeperId,
        timestamp: now,
        itemCode: item.code,
        itemName: item.code,
        uomCode: item.uomCode,
        color: item.color,
        length: item.length,
        sw: item.sw,
        totalWeight: item.totalWeightKg,
        stock: resultingQuantity,
      );

      final Map<String, Object?> updates = {'transactions/$newId': tx.toJson()};
      if (clientId != null) updates['syncedClients/$clientId'] = newId;
      _addWeightUpdate(changes: updates, itemRow: row, delta: stockDelta);

      await root.update(updates);

      transactionDataList.insert(0, tx);
      _syncItemStockInList(itemId: resolvedItemId, newStock: resultingQuantity);
      notifyListeners();
      return newId;
    } catch (_) {
      // The transaction was NOT saved, so give the stock back.
      try {
        await _changeStock(row, -stockDelta, item.code);
      } catch (_) {
        // could not undo (e.g. offline); the original error is more useful
      }
      rethrow;
    }
  }

  // ===================================================================
  // EDIT (admin)
  // ===================================================================

  Future<void> updateTransaction({
    required TransactionModel original,
    required TransactionModel updated,
  }) async {
    final id = original.transactionId!;
    final now = DateTime.now();
    final root = FirebaseDatabase.instance.ref();

    final normalizedDir = _normalizeDirection(updated.direction);
    final resolvedType = _resolveMenuLabel(
      updated.type,
      normalizedDir,
      includeRetired: true,
    );
    final normalizedUpdated = updated.copyWith(
      direction: normalizedDir,
      type: resolvedType,
    );

    final Map<String, Object?> changes = {
      'transactions/$id/locationCode': normalizedUpdated.locationCode,
      'transactions/$id/quantity': normalizedUpdated.quantity,
      'transactions/$id/direction': normalizedUpdated.direction,
      'transactions/$id/type': normalizedUpdated.type,
      'transactions/$id/editedAt': now.toUtc().toIso8601String(),
    };

    final oldRow = await _itemsRepo.requireItem(original);
    final newRow = await _itemsRepo.requireItem(normalizedUpdated);
    final oldItemId = (oldRow.data['id'] as num?)?.toInt() ?? original.itemId;
    final newItemId =
        (newRow.data['id'] as num?)?.toInt() ?? normalizedUpdated.itemId;

    int? syncedOldStock;
    int? syncedNewStock;

    // Change the stock safely first, and remember how to undo it.
    final undo = <(ItemRow, int, String)>[];
    try {
      if (oldRow.key == newRow.key) {
        // Same item: only the difference changes the stock.
        final delta = normalizedUpdated.stockEffect - original.stockEffect;
        if (delta != 0) {
          syncedNewStock = await _changeStock(
            newRow,
            delta,
            normalizedUpdated.itemCode,
          );
          undo.add((newRow, -delta, normalizedUpdated.itemCode));
          _addWeightUpdate(changes: changes, itemRow: newRow, delta: delta);
        }
      } else {
        // Item changed: take the old effect off the old item...
        syncedOldStock = await _changeStock(
          oldRow,
          -original.stockEffect,
          original.itemCode,
        );
        undo.add((oldRow, original.stockEffect, original.itemCode));

        // ...and put the new effect on the new item.
        syncedNewStock = await _changeStock(
          newRow,
          normalizedUpdated.stockEffect,
          normalizedUpdated.itemCode,
        );
        undo.add((
          newRow,
          -normalizedUpdated.stockEffect,
          normalizedUpdated.itemCode,
        ));

        _addWeightUpdate(
          changes: changes,
          itemRow: oldRow,
          delta: -original.stockEffect,
        );
        _addWeightUpdate(
          changes: changes,
          itemRow: newRow,
          delta: normalizedUpdated.stockEffect,
        );
      }

      await root.update(changes);
    } catch (_) {
      // Something failed: undo every stock change made above, newest first.
      for (final (row, delta, code) in undo.reversed) {
        try {
          await _changeStock(row, delta, code);
        } catch (_) {}
      }
      rethrow;
    }

    final index = transactionDataList.indexWhere((t) => t.transactionId == id);
    if (index != -1) {
      transactionDataList[index] = normalizedUpdated.copyWith(
        editedAt: now,
        stock: syncedNewStock ?? transactionDataList[index].stock,
      );
    }

    if (syncedOldStock != null) {
      _syncItemStockInList(itemId: oldItemId, newStock: syncedOldStock);
    }
    if (syncedNewStock != null) {
      _syncItemStockInList(itemId: newItemId, newStock: syncedNewStock);
    }

    notifyListeners();
  }

  // ===================================================================
  // REVERSE (admin)
  // ===================================================================

  Future<String> reverseTransaction({
    required TransactionModel original,
    required String reversedBy,
  }) async {
    if (original.reversed || original.isReversal) {
      throw StateError('This transaction cannot be reversed');
    }

    final id = original.transactionId!;
    final now = DateTime.now();
    final root = FirebaseDatabase.instance.ref();
    final row = await _itemsRepo.requireItem(original);

    // A reversal moves the stock the other way. Check and change it FIRST,
    // so a refused reversal doesn't use up a transaction number.
    final effect = -original.stockEffect;
    final resultingQuantity = await _changeStock(
      row,
      effect,
      original.itemCode,
    );

    late final String newId;
    late final TransactionModel reversal;
    try {
      newId = await _nextTransactionId();
      reversal = TransactionModel(
        transactionId: newId,
        numericId: _numberOf(newId),
        itemId: original.itemId,
        itemCode: original.itemCode,
        itemName: original.itemName,
        locationCode: original.locationCode,
        quantity: original.quantity,
        direction: original.oppositeDirection,
        type: kReversalType.display,
        stockKeeperId: reversedBy,
        timestamp: now,
        reversalOf: id,
        uomCode: original.uomCode,
        color: original.color,
        length: original.length,
        sw: original.sw,
        totalWeight: original.totalWeight,
        warehouse: original.warehouse,
        rack: original.rack,
        shelfNo: original.shelfNo,
        stock: resultingQuantity,
      );

      final Map<String, Object?> changes = {
        'transactions/$newId': reversal.toJson(),
        'transactions/$id/reversed': true,
        'transactions/$id/reversedBy': reversedBy,
        'transactions/$id/reversedAt': now.toUtc().toIso8601String(),
        'transactions/$id/reversalId': newId,
      };
      _addWeightUpdate(changes: changes, itemRow: row, delta: effect);
      await root.update(changes);
    } catch (_) {
      // Not saved, so give the stock back.
      try {
        await _changeStock(row, -effect, original.itemCode);
      } catch (_) {}
      rethrow;
    }

    final index = transactionDataList.indexWhere((t) => t.transactionId == id);
    if (index != -1) {
      transactionDataList[index] = original.copyWith(
        reversed: true,
        reversedBy: reversedBy,
        reversedAt: now,
        reversalId: newId,
        stock: resultingQuantity,
      );
    }
    transactionDataList.insert(0, reversal);

    final itemId = (row.data['id'] as num?)?.toInt() ?? original.itemId;
    _syncItemStockInList(itemId: itemId, newStock: resultingQuantity);

    notifyListeners();
    return newId;
  }
}
