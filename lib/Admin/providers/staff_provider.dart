import 'dart:async';

import 'package:aral_project/Admin/Models/staff_member.dart';
import 'package:aral_project/Admin/providers/staff_repository.dart';
import 'package:flutter/foundation.dart';

/// Holds the staff lists for the Staff page AND the red badge on the
/// bottom bar (`pendingCount`). Both read from here, so they always agree.
///
/// Like a notice board: the repository pins up a new list whenever
/// something changes, and every screen that is looking at the board
/// refreshes by itself.
class StaffProvider extends ChangeNotifier {
  StaffProvider({required StaffRepository repository}) : _repo = repository {
    _subscription = _repo.watchAll().listen(
      (all) {
        _rebuildLists(all);
        _isLoading = false;
        _loadFailed = false;
        notifyListeners();
      },
      onError: (Object _) {
        _isLoading = false;
        _loadFailed = true;
        notifyListeners();
      },
    );
  }

  final StaffRepository _repo;
  StreamSubscription<List<StaffMember>>? _subscription;

  bool _isLoading = true;
  bool _loadFailed = false;

  // The three tab lists are sorted ONCE when the data changes (not on every
  // rebuild of the screen), so scrolling stays smooth.
  List<StaffMember> _pending = const [];
  List<StaffMember> _approved = const [];
  List<StaffMember> _declined = const [];

  // ids of accounts being saved right now → their buttons are disabled so a
  // double tap can't send the same change twice.
  final Set<String> _busyIds = {};

  bool get isLoading => _isLoading;
  bool get loadFailed => _loadFailed;

  /// Newest request first.
  List<StaffMember> get pending => _pending;

  /// Active workers A–Z first, then deactivated (grey) A–Z.
  List<StaffMember> get approved => _approved;

  /// Newest decision first.
  List<StaffMember> get declined => _declined;

  /// The number on the nav badge and on the "Pending" tab.
  int get pendingCount => _pending.length;

  bool isBusy(String id) => _busyIds.contains(id);

  // ---------------- what the admin can do ----------------

  /// pending → approved
  Future<void> approve(String id) => _setStatus(id, StaffStatus.approved);

  /// pending → declined
  Future<void> decline(String id) => _setStatus(id, StaffStatus.declined);

  /// approved → inactive (the page asks "are you sure?" first)
  Future<void> deactivate(String id) => _setStatus(id, StaffStatus.inactive);

  /// inactive / declined → approved
  Future<void> activate(String id) => _setStatus(id, StaffStatus.approved);

  /// "Undo" after approve / decline: back to pending.
  Future<void> undoDecision(String id) => _setStatus(id, StaffStatus.pending);

  Future<void> _setStatus(String id, StaffStatus status) async {
    if (_busyIds.contains(id)) return; // already saving this one
    _busyIds.add(id);
    notifyListeners();
    try {
      await _repo.setStatus(id, status);
      // no need to touch the lists here: the repository sends the new list
      // through the stream and _rebuildLists runs by itself
    } finally {
      _busyIds.remove(id);
      notifyListeners();
    }
  }

  // ---------------- sorting ----------------

  void _rebuildLists(List<StaffMember> all) {
    int byName(StaffMember a, StaffMember b) =>
        a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());

    _pending = all.where((m) => m.status == StaffStatus.pending).toList()
      ..sort((a, b) => b.requestedAt.compareTo(a.requestedAt));

    final active = all.where((m) => m.status == StaffStatus.approved).toList()
      ..sort(byName);
    final inactive = all.where((m) => m.status == StaffStatus.inactive).toList()
      ..sort(byName);
    _approved = [...active, ...inactive];

    _declined = all.where((m) => m.status == StaffStatus.declined).toList()
      ..sort((a, b) {
        final da = a.decidedAt ?? a.requestedAt;
        final db = b.decidedAt ?? b.requestedAt;
        return db.compareTo(da);
      });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
