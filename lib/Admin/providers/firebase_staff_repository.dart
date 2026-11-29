import 'dart:async';

import 'package:aral_project/Admin/Models/staff_member.dart';
import 'package:aral_project/Admin/providers/staff_repository.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

/// The REAL staff data: reads and writes the `users` node.
///
///   users/<uid>/
///     createdAt   "2026-11-29T15:53:00.000Z"   (when they signed up)
///     email, firstName, middleName, lastName
///     role        'admin' | 'worker'
///     status      'pending' | 'approved' | 'inactive' | 'declined'
///     uid
///     decidedAt   (ADDED by this class when the admin approves, declines,
///                  deactivates or activates; used for the "Declined ·
///                  24 Nov 2026" log)
///
/// The Staff page doesn't know any of this. It only talks to
/// [StaffRepository], so this class is the ONLY place that knows how the
/// database is laid out.
class FirebaseStaffRepository implements StaffRepository {
  FirebaseStaffRepository({FirebaseDatabase? database})
    : _usersRef = (database ?? FirebaseDatabase.instance).ref('users');

  final DatabaseReference _usersRef;

  // ───────────────────────── reading (live) ─────────────────────────

  /// `onValue` = Firebase sends the whole `users` node now, and again every
  /// time ANYTHING in it changes. That is what makes a new sign-up appear
  /// on the admin's phone without refreshing.
  @override
  Stream<List<StaffMember>> watchAll() {
    return _usersRef.onValue.map((event) => _parseUsers(event.snapshot.value));
  }

  List<StaffMember> _parseUsers(Object? raw) {
    if (raw is! Map) return const []; // no users yet
    final result = <StaffMember>[];
    raw.forEach((key, value) {
      if (key is! String || value is! Map) return;
      final member = _parseUser(key, value);
      if (member != null) result.add(member);
    });
    return result;
  }

  /// One database record → one [StaffMember]. Returns null for records that
  /// must NOT appear on the Staff page.
  StaffMember? _parseUser(String id, Map data) {
    // The Staff page is for stock keepers. Admins never appear in it.
    if (_text(data['role']).toLowerCase() == 'admin') return null;

    final status = _parseStatus(_text(data['status']));
    if (status == null) {
      // a typo / missing status: skip it, but say so in the console so the
      // problem is easy to find
      debugPrint(
        'Staff: user $id has an unknown status "${data['status']}" → skipped',
      );
      return null;
    }

    // The design shows "@username". The database has no `username` field
    // (yet), so if it is missing we use the first part of the email:
    // "ahmad.k@example.com" → "ahmad.k".
    final email = _text(data['email']);
    var username = _text(data['username']);
    if (username.isEmpty) {
      username = email.contains('@') ? email.split('@').first : email;
    }

    return StaffMember(
      id: id,
      firstName: _text(data['firstName']),
      middleName: _text(data['middleName']),
      lastName: _text(data['lastName']),
      username: username.toLowerCase(),
      status: status,
      // a missing date → 1970, so it simply sorts to the bottom
      requestedAt:
          _parseDate(data['createdAt']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      decidedAt: _parseDate(data['decidedAt']),
    );
  }

  StaffStatus? _parseStatus(String text) {
    final wanted = text.toLowerCase();
    for (final s in StaffStatus.values) {
      if (s.name == wanted) return s;
    }
    return null;
  }

  /// Accepts "2026-11-29T15:53:00.000Z" (what you have now) and also a
  /// number of milliseconds, in case another part of the app saves dates
  /// that way. The result is in the phone's local time.
  DateTime? _parseDate(Object? value) {
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    }
    return null;
  }

  String _text(Object? value) => value == null ? '' : '$value'.trim();

  // ───────────────────────── writing ─────────────────────────

  /// Changes ONE person's status. Only these two fields are touched, so the
  /// rest of the record (email, names, role…) can't be damaged.
  @override
  Future<void> setStatus(String id, StaffStatus status) {
    return _usersRef
        .child(id)
        .update({
          'status': status.name,
          // Same text format as createdAt. `null` DELETES the field, which
          // is what Undo needs (a pending request has no decision date).
          'decidedAt': status == StaffStatus.pending
              ? null
              : DateTime.now().toUtc().toIso8601String(),
        })
        // If the connection drops half-way, don't leave the buttons
        // spinning forever: the page shows "Couldn't … Try again."
        .timeout(const Duration(seconds: 15));
  }
}
