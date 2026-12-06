import 'dart:async';

import 'package:aral_project/Admin/admin_routing.dart';
import 'package:aral_project/Auth/role_auth_gate.dart';
import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/Landing/splash_common.dart';
import 'package:aral_project/Landing/splash_graphite.dart';
import 'package:aral_project/StockKeeper/Step1Page/scan_product_page.dart';
import 'package:aral_project/StockKeeper/worker_routing.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// THE FIRST SCREEN: the logic only. The DESIGN lives in splash_graphite.dart.
//
// WHAT HAPPENS:
//   • Someone is already signed in → the splash plays its opening, then the
//     app goes straight on (the gate sends them to their home screen).
//   • Nobody is signed in → the splash WAITS. "Get started" or "Log in" moves
//     on to the sign-in page. (Both go to the same place for now; when we
//     redesign sign-in, "Get started" can open the Sign-up tab.)
// ─────────────────────────────────────────────────────────────────────────

/// How long a signed-in user sees the splash before it moves on by itself.
/// Long enough for the whole opening (2.7 s) to finish, plus a short pause.
const Duration kSignedInSplash = Duration(milliseconds: 3800);

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  Timer? _autoTimer;
  bool _navigating = false;
  late final bool _alreadySignedIn;

  @override
  void initState() {
    super.initState();
    // read (not watch): we need the service ONCE, not updates.
    final auth = context.read<StaffAuthService>();
    // Firebase keeps the session on the phone; currentUser is non-null if
    // someone signed in earlier and did not log out.
    // kAlwaysShowSplashButtons (splash_common.dart) pretends nobody is signed
    // in, so you can look at the design as long as you like.
    _alreadySignedIn = auth.currentUser != null && !kAlwaysShowSplashButtons;

    if (_alreadySignedIn) {
      _autoTimer = Timer(kSignedInSplash, () {
        unawaited(_goNext());
      });
    }
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    super.dispose();
  }

  Future<void> _goNext() async {
    if (!mounted || _navigating) return;
    _navigating = true;

    final authService = context.read<StaffAuthService>();

    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => RoleAuthGate(
          authService: authService,
          adminHome: const AdminRouting(),
          storekeeperHome: const WorkerRouting(
            title: 'Product Scanner',
            child: ScanProductPage(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // null buttons = "already signed in" (the design hides them).
    final VoidCallback? go = _alreadySignedIn ? null : () => unawaited(_goNext());
    return SplashGraphite(onGetStarted: go, onLogin: go);
  }
}