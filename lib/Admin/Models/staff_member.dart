///   pending  → just signed up, waiting for the admin
///   approved → active stock keeper, can log in
///   inactive → was approved, then deactivated by the admin, can't log in
///   declined → the admin said no to the request, can't log in
///
/// Fix 3.5: this is the ONE status enum for the whole app (the login code
/// used to have its own copy with only 3 values, so "inactive" was read as
/// "pending").
enum StaffStatus {
  pending,
  approved,
  inactive,
  declined;

  /// Reads the text saved in Firebase ('approved', 'inactive'…).
  /// The old word 'rejected' counts as declined.
  /// Returns null for an unknown or missing value.
  static StaffStatus? tryParse(Object? raw) {
    final text = '${raw ?? ''}'.trim().toLowerCase();
    if (text == 'rejected') return declined;
    for (final s in values) {
      if (s.name == text) return s;
    }
    return null;
  }

  /// Only approved people may open the app.
  bool get canLogIn => this == approved;
}

/// One stock keeper's account, as the admin sees it on the Staff page.
class StaffMember {
  const StaffMember({
    required this.id,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    required this.username,
    required this.status,
    required this.requestedAt,
    this.decidedAt,
  });

  final String id;
  final String firstName;
  final String middleName;
  final String lastName;

  /// Saved in lower case (Ahmad.K and ahmad.k are the same user).
  final String username;
  final StaffStatus status;

  /// When the person signed up ("2 h ago" on a pending card).
  final DateTime requestedAt;

  /// When the admin last decided (approve / decline / deactivate / activate).
  /// `null` while the request is still pending.
  final DateTime? decidedAt;

  /// "Ahmad Khaled Saleh" (skips an empty middle name).
  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((p) => p.trim().isNotEmpty).join(' ');

  /// "AS" = first letter of the first name + first letter of the last name.
  String get initials {
    final a = firstName.trim().isEmpty ? '' : firstName.trim()[0];
    final b = lastName.trim().isEmpty ? '' : lastName.trim()[0];
    return (a + b).toUpperCase();
  }

  /// A COPY of this member with a new status. (The object itself never
  /// changes: that is what makes the lists easy to reason about.)
  /// [decidedAt] = null clears the date, used when the admin taps Undo and
  /// the request goes back to "pending".
  StaffMember withStatus(StaffStatus newStatus, {DateTime? decidedAt}) {
    return StaffMember(
      id: id,
      firstName: firstName,
      middleName: middleName,
      lastName: lastName,
      username: username,
      status: newStatus,
      requestedAt: requestedAt,
      decidedAt: decidedAt,
    );
  }
}
