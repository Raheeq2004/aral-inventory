import 'dart:async';

import 'package:aral_project/Admin/Models/staff_member.dart';

/// WHERE the staff accounts come from.
///
/// Think of it as a socket on the wall. The Staff page and StaffProvider
/// plug into the socket and don't care what is behind it. Today that is
/// FirebaseStaffRepository (the real `users` node).
///
/// Keeping this small interface means the screens never know about
/// Firebase, so the database layout can change without touching them.
abstract class StaffRepository {
  /// Sends the FULL list now, and again every time anything changes
  /// ("lists update live", like Firebase's `onValue`). A new sign-up shows
  /// up on the admin's phone without refreshing.
  Stream<List<StaffMember>> watchAll();

  /// Changes one account's status. Needs the internet.
  Future<void> setStatus(String id, StaffStatus status);
}
