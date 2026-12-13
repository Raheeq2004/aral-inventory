import 'package:aral_project/Admin/Models/staff_member.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

// Fix 3.5: one StaffStatus for the whole app (in staff_member.dart).
// Exported here so the login files get it with this import.
export 'package:aral_project/Admin/Models/staff_member.dart' show StaffStatus;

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
  final StaffStatus status;
}

class StaffSessionResult {
  const StaffSessionResult({
    required this.status,
    required this.email,
    this.role = StaffRole.storekeeper,
    this.user,
    this.isNewUser = false,
  });

  final StaffStatus status;
  final String email;
  final StaffRole role;
  final User? user;
  final bool isNewUser;
}

class StaffAuthService {
  StaffAuthService({
    FirebaseAuth? auth,
    FirebaseDatabase? database,
    GoogleSignIn? googleSignIn,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _db = database ?? FirebaseDatabase.instance,
       _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  final FirebaseAuth _auth;
  final FirebaseDatabase _db;
  final GoogleSignIn _googleSignIn;

  static Future<void>? _googleInitFuture;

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

  /// Missing or unknown → pending (can't log in), same as before.
  static StaffStatus parseStatus(Object? rawStatus) =>
      StaffStatus.tryParse(rawStatus) ?? StaffStatus.pending;

  Future<void> _ensureGoogleInitialized() {
    _googleInitFuture ??= _googleSignIn.initialize();
    return _googleInitFuture!;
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

  Future<({StaffProfile profile, bool created})> _ensureProfileExists(
    User user,
    String fallbackEmail,
  ) async {
    final existing = await fetchProfile(user.uid);
    if (existing != null) return (profile: existing, created: false);

    final displayName = (user.displayName ?? '').trim();
    final parts = displayName.isEmpty
        ? <String>[]
        : displayName.split(RegExp(r'\s+'));
    final firstName = parts.isNotEmpty ? parts.first : '';
    final middleName = parts.length > 2
        ? parts.sublist(1, parts.length - 1).join(' ')
        : '';
    final lastName = parts.length > 1 ? parts.last : '';
    final email = (user.email ?? fallbackEmail).trim().toLowerCase();
    final nowIso = DateTime.now().toUtc().toIso8601String();

    await _db.ref('users/${user.uid}').set({
      'uid': user.uid,
      'email': email,
      'firstName': firstName,
      'middleName': middleName,
      'lastName': lastName,
      'role': 'storekeeper',
      'status': StaffStatus.pending.name,
      'createdAt': nowIso,
    });

    return (
      profile: StaffProfile(
        uid: user.uid,
        email: email,
        role: StaffRole.storekeeper,
        status: StaffStatus.pending,
      ),
      created: true,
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
      'status': StaffStatus.pending.name,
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

    final ensured = await _ensureProfileExists(user, cleanEmail);
    final profile = ensured.profile;
    final resolvedEmail = profile.email.isNotEmpty ? profile.email : cleanEmail;

    if (!profile.status.canLogIn) {
      await _auth.signOut();
      return StaffSessionResult(
        status: profile.status,
        role: profile.role,
        email: resolvedEmail,
        user: null,
        isNewUser: ensured.created,
      );
    }

    return StaffSessionResult(
      status: StaffStatus.approved,
      role: profile.role,
      email: resolvedEmail,
      user: user,
      isNewUser: ensured.created,
    );
  }

  /// Returns null if the user cancelled the Google account picker.
  /// Returns null if the user cancelled the Google sign-in flow.
  Future<StaffSessionResult?> signInWithGoogle() =>
      _runAuthFlow(_signInWithGoogle);
  Future<StaffSessionResult?> _signInWithGoogle() async {
    User? user;
    String fallbackEmail = '';

    if (kIsWeb) {
      try {
        final provider = GoogleAuthProvider()
          ..setCustomParameters({'prompt': 'select_account'});

        final UserCredential cred = await _auth.signInWithPopup(provider);
        user = cred.user;
        fallbackEmail = (user?.email ?? '').trim().toLowerCase();
      } on FirebaseAuthException catch (e) {
        if (e.code == 'popup-closed-by-user' ||
            e.code == 'cancelled-popup-request') {
          return null;
        }
        rethrow;
      }
    } else {
      await _ensureGoogleInitialized();

      // Clear any previously cached Google account so the OS picker always opens.
      try {
        await _googleSignIn.disconnect();
      } catch (_) {}

      const scopes = ['email', 'profile'];
      final GoogleSignInAccount googleUser;
      try {
        googleUser = await _googleSignIn.authenticate(scopeHint: scopes);
      } on GoogleSignInException catch (e) {
        if (e.code == GoogleSignInExceptionCode.canceled) return null;
        rethrow;
      }

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final authClient = googleUser.authorizationClient;
      final authz =
          await authClient.authorizationForScopes(scopes) ??
          await authClient.authorizeScopes(scopes);

      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: authz.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential cred = await _auth.signInWithCredential(credential);
      user = cred.user;
      fallbackEmail = googleUser.email.trim().toLowerCase();
    }

    if (user == null) {
      throw FirebaseAuthException(
        code: 'google-sign-in-failed',
        message: 'Could not complete Google sign-in.',
      );
    }

    final ensured = await _ensureProfileExists(user, fallbackEmail);
    final profile = ensured.profile;
    final resolvedEmail = profile.email.isNotEmpty
        ? profile.email
        : fallbackEmail;

    if (!profile.status.canLogIn) {
      await _auth.signOut();
      if (!kIsWeb) {
        await _googleSignIn.signOut();
      }
      return StaffSessionResult(
        status: profile.status,
        role: profile.role,
        email: resolvedEmail,
        user: null,
        isNewUser: ensured.created,
      );
    }

    return StaffSessionResult(
      status: StaffStatus.approved,
      role: profile.role,
      email: resolvedEmail,
      user: user,
      isNewUser: ensured.created,
    );
  }

  Future<void> sendPasswordResetEmail(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    await _auth.sendPasswordResetEmail(email: cleanEmail);
  }

  Future<void> signOut() async {
    await _auth.signOut();
    if (!kIsWeb) {
      await _googleSignIn.signOut();
    }
  }
}
