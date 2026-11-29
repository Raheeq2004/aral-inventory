import 'package:aral_project/Auth/login_page.dart';
import 'package:aral_project/Auth/sign_up_page.dart';
import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class RoleAuthGate extends StatefulWidget {
  const RoleAuthGate({
    super.key,
    required this.adminHome,
    required this.storekeeperHome,
    this.authService,
  });

  final Widget adminHome;
  final Widget storekeeperHome;
  final StaffAuthService? authService;

  @override
  State<RoleAuthGate> createState() => _RoleAuthGateState();
}

class _RoleAuthGateState extends State<RoleAuthGate> {
  late final StaffAuthService _auth = widget.authService ?? StaffAuthService();
  bool _showSignUp = false;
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

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _auth.authStateChanges,
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = authSnapshot.data;
        if (user == null) {
          _resetCachedProfile();

          if (_showSignUp) {
            return SignUpPage(
              authService: _auth,
              onGoToLogin: () => setState(() => _showSignUp = false),
            );
          }

          return LoginPage(
            authService: _auth,
            onApprovedLogin: () => setState(() => _resetCachedProfile()),
            onOpenSignUp: () => setState(() => _showSignUp = true),
          );
        }

        return FutureBuilder<StaffProfile?>(
          future: _profileForUser(user),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final profile = profileSnapshot.data;
            if (profile == null ||
                profile.status != StaffAccountStatus.approved) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _resetCachedProfile();
                  _auth.signOut();
                }
              });
              return LoginPage(
                authService: _auth,
                onApprovedLogin: () => setState(() => _resetCachedProfile()),
                onOpenSignUp: () => setState(() => _showSignUp = true),
              );
            }

            return profile.role == StaffRole.admin
                ? widget.adminHome
                : widget.storekeeperHome;
          },
        );
      },
    );
  }
}
