import 'dart:async';
import 'dart:convert';

import 'package:aral_project/StockKeeper/models/pending_transaction.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef PendingPusher = Future<String?> Function(PendingTransaction t);

class PendingSyncProvider extends ChangeNotifier {
  PendingSyncProvider({
    List<PendingTransaction> items = const [],
    PendingPusher? pusher,
    bool persist = true,
  }) : _items = List.of(items),
       _pusher = pusher,
       _persist = persist;

  final PendingPusher? _pusher;

  final bool _persist;

  static const String _storageKey = 'pending_sync_v1';

  /// Pending + failed rows are ALWAYS kept (they are real unsent work).
  /// Synced rows are only history, so we keep the newest 50.
  static const int _maxSynced = 50;

  factory PendingSyncProvider.demo() {
    final now = DateTime.now();
    DateTime at(int h, int m) => DateTime(now.year, now.month, now.day, h, m);
    return PendingSyncProvider(
      persist: false,
      items: [
        PendingTransaction(
          id: 'd1',
          itemName: 'Aluminum Profile 6063-T5',
          direction: 'IN',
          quantity: 20,
          location: 'WH1 / B3 / S2',
          savedAt: at(10, 42),
        ),
        PendingTransaction(
          id: 'd2',
          itemName: 'Aluminum Sheet 1050 – 2mm',
          direction: 'OUT',
          quantity: 6,
          location: 'WH1 / A1 / S4',
          savedAt: at(10, 42),
        ),
        PendingTransaction(
          id: 'd3',
          itemName: 'Window Frame Profile 45mm',
          direction: 'IN',
          quantity: 40,
          location: 'WH2 / C2 / S1',
          savedAt: at(10, 30),
          status: SyncStatus.synced,
          syncedAt: at(10, 58),
        ),
        PendingTransaction(
          id: 'd4',
          itemName: 'Door Handle Set – Black',
          direction: 'OUT',
          quantity: 12,
          location: 'WH1 / D4 / S3',
          savedAt: at(10, 20),
          status: SyncStatus.synced,
          syncedAt: at(10, 58),
        ),
        PendingTransaction(
          id: 'd5',
          itemName: 'Aluminum Profile 6060-T6',
          direction: 'OUT',
          quantity: 30,
          location: 'WH1 / B1 / S1',
          savedAt: at(10, 10),
          status: SyncStatus.failed,
          error: 'Could not reach the server',
        ),
      ],
    );
  }

  /// Newest first.
  final List<PendingTransaction> _items;
  bool _isOnline = true;
  bool _isSyncing = false;
  bool _loaded = false;
  int _syncDone = 0;
  int _syncTotal = 0;

  List<PendingTransaction> get items => List.unmodifiable(_items);
  bool get isOnline => _isOnline;
  bool get isSyncing => _isSyncing;
  int get syncDone => _syncDone; // the "2" in "2 of 3"
  int get syncTotal => _syncTotal; // the "3" in "2 of 3"

  int get waitingCount =>
      _items.where((t) => t.status == SyncStatus.pending).length;

  /// How many could NOT be sent (e.g. the server refused: not enough stock).
  /// Shown as a RED badge on the drawer icon, so the keeper notices.
  int get failedCount =>
      _items.where((t) => t.status == SyncStatus.failed).length;

  // ---------------- saved on the phone ----------------

  /// Call ONCE at app start. Reads the saved list back from the phone, so
  /// transactions saved offline survive a refresh / restart / app kill.
  Future<void> load() async {
    if (!_persist) {
      _loaded = true;
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null) {
        final saved = (jsonDecode(raw) as List)
            .map(
              (e) => PendingTransaction.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList();
        // anything added while we were loading stays too
        final known = _items.map((t) => t.id).toSet();
        _items.addAll(saved.where((t) => !known.contains(t.id)));
        _items.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      }
    } catch (e) {
      // unreadable data → start with what we have (reason in the console)
      debugPrint('PendingSync: could not read the saved list: $e');
    }
    _loaded = true;
    _commit();
    // transactions left over from last time: send them now if we can
    if (_isOnline && waitingCount > 0) unawaited(syncAll());
  }

  /// Drops the oldest synced rows above the limit, tells the UI, and saves.
  void _commit() {
    var syncedSeen = 0;
    _items.removeWhere(
      (t) => t.status == SyncStatus.synced && ++syncedSeen > _maxSynced,
    );
    notifyListeners();
    unawaited(_save());
  }

  Future<void> _save() async {
    // never save before load() finished, or we would overwrite the old list
    if (!_persist || !_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(_items.map((t) => t.toJson()).toList()),
      );
    } catch (e) {
      // saving is best-effort; the list in memory still works
      debugPrint('PendingSync: could not save the list: $e');
    }
  }

  // ---------------- what other pages / services call ----------------

  /// Offline save: the transaction waits here until it can be sent.
  void add(PendingTransaction t) {
    _items.insert(0, t);
    _commit();
  }

  /// Online save: it already reached the server, so just log it as Synced.
  void recordSynced({
    required String id,
    required String itemName,
    required String direction,
    required int quantity,
    required String location,
  }) {
    final now = DateTime.now();
    _items.insert(
      0,
      PendingTransaction(
        id: id,
        itemName: itemName,
        direction: direction,
        quantity: quantity,
        location: location,
        savedAt: now,
        status: SyncStatus.synced,
        syncedAt: now,
      ),
    );
    _commit();
  }

  /// Call from the connectivity stream. Going back online starts the sync
  /// by itself.
  void setOnline(bool online) {
    if (_isOnline == online) return;
    _isOnline = online;
    notifyListeners();
    if (online && waitingCount > 0) unawaited(syncAll());
  }

  /// "Sync now" button.
  Future<void> syncAll() => _sync(
    _items
        .where((t) => t.status == SyncStatus.pending)
        .map((t) => t.id)
        .toList(),
  );

  /// Tap on a "Sync failed" row.
  Future<void> retry(String id) async {
    _replace(id, (t) => t.copyWith(status: SyncStatus.pending));
    _commit();
    await _sync([id]);
  }

  Future<void> _sync(List<String> ids) async {
    if (_isSyncing || !_isOnline || ids.isEmpty) return;
    _isSyncing = true;
    _syncDone = 0;
    _syncTotal = ids.length;
    notifyListeners();

    for (final id in ids) {
      final result = await _pushToServer(id);
      _replace(
        id,
        (t) => result == null
            ? t.copyWith(status: SyncStatus.synced, syncedAt: DateTime.now())
            : t.copyWith(status: SyncStatus.failed, error: result),
      );
      _syncDone++;
      _commit(); // saved after EACH one, so progress survives a crash
    }

    _isSyncing = false;
    notifyListeners();
  }

  Future<String?> _pushToServer(String id) async {
    final i = _items.indexWhere((t) => t.id == id);
    if (i == -1) return null;
    final push = _pusher;
    if (push == null) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      return null;
    }
    try {
      return await push(_items[i]);
    } catch (e) {
      return 'Could not reach the server';
    }
  }

  void _replace(
    String id,
    PendingTransaction Function(PendingTransaction) change,
  ) {
    final i = _items.indexWhere((t) => t.id == id);
    if (i != -1) _items[i] = change(_items[i]);
  }
}