import 'dart:async';

import 'package:aral_project/Admin/Models/staff_member.dart';

/// WHERE the staff accounts come from.
///
/// Think of it as a socket on the wall. The Staff page plugs into the
/// socket and doesn't care what is behind it:
///   • today   → FakeStaffRepository (demo data in memory)
///   • later   → a Firebase repository (after Raheeq decides the fields
///               like status / decidedAt / decidedBy and the auth logic)
///
/// When that day comes you write ONE new class that `implements
/// StaffRepository` and change ONE line in main.dart. The page and the
/// provider stay exactly as they are.
abstract class StaffRepository {
  /// Sends the FULL list now, and again every time anything changes
  /// ("lists update live", like Firebase's `onValue`). A new sign-up shows
  /// up on the admin's phone without refreshing.
  Stream<List<StaffMember>> watchAll();

  /// Changes one account's status. Needs the internet in the real version.
  Future<void> setStatus(String id, StaffStatus status);
}

/// Demo data for building the UI. Nothing is saved anywhere: close the app
/// and everything goes back to the start.
class FakeStaffRepository implements StaffRepository {
  FakeStaffRepository() : _members = _demoData();

  final List<StaffMember> _members;

  // `broadcast` = more than one listener is allowed.
  final StreamController<List<StaffMember>> _changes =
      StreamController<List<StaffMember>>.broadcast();

  @override
  Stream<List<StaffMember>> watchAll() async* {
    yield List.unmodifiable(_members); // the list right now
    yield* _changes.stream; // then every change after that
  }

  @override
  Future<void> setStatus(String id, StaffStatus status) async {
    // pretend the network takes a moment (so you can SEE the spinner)
    await Future<void>.delayed(const Duration(milliseconds: 350));

    final i = _members.indexWhere((m) => m.id == id);
    if (i == -1) return;

    _members[i] = _members[i].withStatus(
      status,
      // pending (= Undo) has no decision date; everything else = "now"
      decidedAt: status == StaffStatus.pending ? null : DateTime.now(),
    );
    _changes.add(List.unmodifiable(_members));
  }

  // The same people as in the design file (A7, A7c, A7g).
  static List<StaffMember> _demoData() {
    final now = DateTime.now();
    final twoHoursAgo = now.subtract(const Duration(hours: 2));
    final yesterday = DateTime(now.year, now.month, now.day - 1, 15, 30);

    StaffMember person(
      String id,
      String first,
      String middle,
      String last,
      String username,
      StaffStatus status, {
      required DateTime requestedAt,
      DateTime? decidedAt,
    }) => StaffMember(
      id: id,
      firstName: first,
      middleName: middle,
      lastName: last,
      username: username,
      status: status,
      requestedAt: requestedAt,
      decidedAt: decidedAt,
    );

    return [
      // waiting for the admin
      person(
        'u1',
        'Ahmad',
        'Khaled',
        'Saleh',
        'ahmad.k',
        StaffStatus.pending,
        requestedAt: twoHoursAgo,
      ),
      person(
        'u2',
        'Rami',
        'Fadi',
        'Kassab',
        'rami.k',
        StaffStatus.pending,
        requestedAt: yesterday,
      ),
      // approved (one of them was deactivated later)
      person(
        'u3',
        'Lina',
        'Omar',
        'Haddad',
        'lina.h',
        StaffStatus.approved,
        requestedAt: DateTime(2026, 9, 2),
        decidedAt: DateTime(2026, 9, 3),
      ),
      person(
        'u4',
        'Yousef',
        'Sami',
        'Nasser',
        'yousef.n',
        StaffStatus.approved,
        requestedAt: DateTime(2026, 9, 10),
        decidedAt: DateTime(2026, 9, 10),
      ),
      person(
        'u5',
        'Omar',
        'Ali',
        'Hamdan',
        'omar.h',
        StaffStatus.inactive,
        requestedAt: DateTime(2026, 8, 20),
        decidedAt: DateTime(2026, 11, 1),
      ),
      // declined log
      person(
        'u6',
        'Sami',
        'Majed',
        'Odeh',
        'sami.o',
        StaffStatus.declined,
        requestedAt: DateTime(2026, 11, 24),
        decidedAt: DateTime(2026, 11, 24),
      ),
      person(
        'u7',
        'Hala',
        'Tareq',
        'Zoubi',
        'hala.z',
        StaffStatus.declined,
        requestedAt: DateTime(2026, 11, 19),
        decidedAt: DateTime(2026, 11, 19),
      ),
      person(
        'u8',
        'Karam',
        'Adel',
        'Issa',
        'karam.i',
        StaffStatus.declined,
        requestedAt: DateTime(2026, 11, 12),
        decidedAt: DateTime(2026, 11, 12),
      ),
    ];
  }
}
