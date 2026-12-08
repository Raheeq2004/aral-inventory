import 'package:aral_project/Landing/splash_aurora.dart';
import 'package:flutter/material.dart';

/// The splash screen is now the bright AURORA design (splash_aurora.dart).
///
/// WHY this small file still exists: landing_page.dart still says
/// `SplashGraphite(...)`. Keeping this name means landing_page.dart does NOT
/// have to change (it holds a local edit that must never be committed).
/// It only passes the two buttons on to the new design.
///
/// Later cleanup (optional): in landing_page.dart change the import and the
/// name to `SplashAurora`, then delete this file.
class SplashGraphite extends StatelessWidget {
  const SplashGraphite({
    super.key,
    required this.onGetStarted,
    required this.onLogin,
  });

  final VoidCallback? onGetStarted;
  final VoidCallback? onLogin;

  @override
  Widget build(BuildContext context) {
    return SplashAurora(onGetStarted: onGetStarted, onLogin: onLogin);
  }
}