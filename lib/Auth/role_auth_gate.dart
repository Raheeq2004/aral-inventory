import 'package:aral_project/Auth/auth_page.dart';
import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class RoleAuthGate extends StatefulWidget {
  const RoleAuthGate({
    super.key,
    required this.adminHome,
    required this.storekeeperHome,
    required this.authService,
  });

  final Widget adminHome;
  final Widget storekeeperHome;

  /// The ONE auth service from main.dart (fix 4.3: required, so the gate
  /// can never quietly make a second, separate one).
  final StaffAuthService authService;

  @override
  State<RoleAuthGate> createState() => _RoleAuthGateState();
}

class _RoleAuthGateState extends State<RoleAuthGate> {
  late final StaffAuthService _auth = widget.authService;

  // Must be created once. `authStateChanges` returns a NEW stream on every
  // call; passing it straight into StreamBuilder would re-subscribe on every
  // rebuild, flash the spinner, and destroy the AuthPage state.
  late final Stream<User?> _authStream = _auth.authStateChanges;

  String? _loadedUid;
  Future<StaffProfile?>? _profileFuture;

  Future<StaffProfile?> _profileForUser(User user) {
    if (_loadedUid != user.uid || _profileFuture == null) {
      _loadedUid = user.uid;
      _profileFuture = _auth.fetchProfile(user.uid);
    }
    return _profileFuture!;
  }

  void _resetCachedProfile() {
    _loadedUid = null;
    _profileFuture = null;
  }

  Widget _authPage() => AuthPage(
    authService: _auth,
    onApprovedLogin: () => setState(_resetCachedProfile),
  );

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _auth.authFlowInProgress,
      builder: (context, flowBusy, _) {
        return StreamBuilder<User?>(
          stream: _authStream,
          builder: (context, authSnapshot) {
            if (authSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            // currentUser is cleared as soon as signOut() completes, even if
            // the stream event arrives a moment later.
            final user = _auth.currentUser == null ? null : authSnapshot.data;

            // While a sign-up / login is running, Firebase briefly holds a
            // signed-in session. Ignore it so AuthPage keeps its state and
            // can show "Request sent" or the approval banners.
            if (user == null || flowBusy) {
              if (user == null) _resetCachedProfile();
              return _authPage();
            }

            return FutureBuilder<StaffProfile?>(
              future: _profileForUser(user),
              builder: (context, profileSnapshot) {
                if (profileSnapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  );
                }

                final profile = profileSnapshot.data;
                if (profile == null || !profile.status.canLogIn) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      _resetCachedProfile();
                      _auth.signOut();
                    }
                  });
                  return _authPage();
                }

                return profile.role == StaffRole.admin
                    ? widget.adminHome
                    : widget.storekeeperHome;
              },
            );
          },
        );
      },
    );
  }
}
