import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

enum StaffAccountStatus { pending, approved, rejected }

enum StaffRole { admin, storekeeper }

class StaffProfile {
  const StaffProfile({
    required this.uid,
    required this.email,
    required this.role,
    required this.status,
  });

  final String uid;
  final String email;
  final StaffRole role;
  final StaffAccountStatus status;
}

class StaffSessionResult {
  const StaffSessionResult({
    required this.status,
    required this.email,
    this.role = StaffRole.storekeeper,
    this.user,
  });

  final StaffAccountStatus status;
  final String email;
  final StaffRole role;
  final User? user;
}

class StaffAuthService {
  StaffAuthService({FirebaseAuth? auth, FirebaseDatabase? database})
    : _auth = auth ?? FirebaseAuth.instance,
      _db = database ?? FirebaseDatabase.instance;

  final FirebaseAuth _auth;
  final FirebaseDatabase _db;

  /// True while register/sign-in is running. RoleAuthGate uses this to ignore
  /// the temporary Firebase session so Login/SignUp pages stay mounted and can
  /// show "Request sent" and the approval banners.
  final ValueNotifier<bool> authFlowInProgress = ValueNotifier(false);

  Future<T> _runAuthFlow<T>(Future<T> Function() action) async {
    authFlowInProgress.value = true;
    try {
      return await action();
    } finally {
      authFlowInProgress.value = false;
    }
  }

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  static StaffRole parseRole(Object? rawRole) {
    final value = (rawRole ?? '').toString().trim().toLowerCase();
    if (value == 'admin') return StaffRole.admin;
    return StaffRole.storekeeper;
  }

  static StaffAccountStatus parseStatus(Object? rawStatus) {
    final value = (rawStatus ?? '').toString().trim().toLowerCase();
    return switch (value) {
      'approved' => StaffAccountStatus.approved,
      'rejected' || 'declined' => StaffAccountStatus.rejected,
      _ => StaffAccountStatus.pending,
    };
  }

  Future<StaffProfile?> fetchProfile(String uid) async {
    final snap = await _db.ref('users/$uid').get();
    if (!snap.exists || snap.value is! Map) return null;
    final map = Map<String, dynamic>.from(snap.value as Map);
    return StaffProfile(
      uid: uid,
      email: (map['email'] ?? '').toString(),
      role: parseRole(map['role']),
      status: parseStatus(map['status']),
    );
  }

  Future<StaffProfile> _ensureProfileExists(
    User user,
    String fallbackEmail,
  ) async {
    final existing = await fetchProfile(user.uid);
    if (existing != null) return existing;

    final displayName = (user.displayName ?? '').trim();
    final parts = displayName.isEmpty
        ? <String>[]
        : displayName.split(RegExp(r'\s+'));
    final firstName = parts.isNotEmpty ? parts.first : '';
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';
    final email = (user.email ?? fallbackEmail).trim().toLowerCase();
    final nowIso = DateTime.now().toUtc().toIso8601String();

    await _db.ref('users/${user.uid}').set({
      'uid': user.uid,
      'email': email,
      'firstName': firstName,
      'middleName': '',
      'lastName': lastName,
      'role': 'storekeeper',
      'status': 'pending',
      'createdAt': nowIso,
    });

    return StaffProfile(
      uid: user.uid,
      email: email,
      role: StaffRole.storekeeper,
      status: StaffAccountStatus.pending,
    );
  }

  Future<void> registerPendingAccount({
    required String firstName,
    required String middleName,
    required String lastName,
    required String email,
    required String password,
    StaffRole role = StaffRole.storekeeper,
  }) => _runAuthFlow(
    () => _registerPendingAccount(
      firstName: firstName,
      middleName: middleName,
      lastName: lastName,
      email: email,
      password: password,
      role: role,
    ),
  );

  Future<void> _registerPendingAccount({
    required String firstName,
    required String middleName,
    required String lastName,
    required String email,
    required String password,
    StaffRole role = StaffRole.storekeeper,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cred = await _auth.createUserWithEmailAndPassword(
      email: cleanEmail,
      password: password,
    );

    final user = cred.user;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-creation-failed',
        message: 'Could not create user account.',
      );
    }

    final uid = user.uid;
    final fullName = [
      firstName.trim(),
      middleName.trim(),
      lastName.trim(),
    ].where((part) => part.isNotEmpty).join(' ');

    if (fullName.isNotEmpty) {
      await user.updateDisplayName(fullName);
    }

    final roleValue = role == StaffRole.admin ? 'admin' : 'storekeeper';
    final nowIso = DateTime.now().toUtc().toIso8601String();

    await _db.ref('users/$uid').set({
      'uid': uid,
      'email': cleanEmail,
      'firstName': firstName.trim(),
      'middleName': middleName.trim(),
      'lastName': lastName.trim(),
      'role': roleValue,
      'status': 'pending',
      'createdAt': nowIso,
    });

    await _auth.signOut();
  }

  Future<StaffSessionResult> signInWithEmail({
    required String email,
    required String password,
  }) => _runAuthFlow(() => _signInWithEmail(email: email, password: password));

  Future<StaffSessionResult> _signInWithEmail({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cred = await _auth.signInWithEmailAndPassword(
      email: cleanEmail,
      password: password,
    );

    final user = cred.user;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'No user session returned.',
      );
    }

    final profile = await _ensureProfileExists(user, cleanEmail);
    final role = profile.role;
    final status = profile.status;
    final resolvedEmail = profile.email.isNotEmpty ? profile.email : cleanEmail;

    if (status != StaffAccountStatus.approved) {
      await _auth.signOut();
      return StaffSessionResult(
        status: status,
        role: role,
        email: resolvedEmail,
        user: null,
      );
    }

    return StaffSessionResult(
      status: StaffAccountStatus.approved,
      role: role,
      email: resolvedEmail,
      user: user,
    );
  }

  Future<void> signOut() => _auth.signOut();
}
