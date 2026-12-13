import 'package:aral_project/SharedComponents/staged_reveal.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// Shared by all the auth pieces: mode, layout, timing and the fade-in.
// (Split out of auth_widgets.dart, fix 4.6.)

// ─────────────────────────────────────────────────────────────────────────────
// THE PIECES OF THE LOG IN / SIGN UP PAGES  ·  design "A"
//
//   ┌──────────────────────────┐
//   │  bright mint header      │  logo, ARAL INVENTORY, title, sentence
//   │   ╭──╮  Log in | Sign up │  a wave; the crest slides under the tab
//   │──╯  ╰───────────────────│
//   │  light page              │  fields, buttons, Google, footer link
//   └──────────────────────────┘
//
// Colours, radii and sizes all come from AppTheme. The logic (what happens
// when you press a button) stays in auth_page.dart.
// ─────────────────────────────────────────────────────────────────────────────

enum AuthMode { login, signUp }

abstract final class AuthLayout {
  /// On wide screens the content is capped to this width; the bright header
  /// background still spans the full width.
  static const double maxWidth = 480;
}

/// When each part of the page appears, in milliseconds from the start of the
/// opening (same idea and same rhythm as the splash screen).
abstract final class AuthTiming {
  static const RevealTimeline timeline = RevealTimeline(1700);

  static const int logo = 0;
  static const int name = 150;
  static const int title = 300;
  static const int switcher = 500;
  static const int fields = 650;
  static const int actions = 850;

  /// How long ONE part takes to fade in.
  static const int part = 600;
}

/// Fades a part of the page in, at one of the moments in [AuthTiming].
/// `intro` is the controller that counts 0 → 1 over AuthTiming.timeline.
class AuthReveal extends StatelessWidget {
  const AuthReveal({
    super.key,
    required this.intro,
    required this.startMs,
    required this.child,
    this.rise = AppTheme.spaceMd,
  });

  final Animation<double> intro;
  final int startMs;
  final double rise;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return StagedReveal.ms(
      animation: intro,
      timeline: AuthTiming.timeline,
      startMs: startMs,
      durationMs: AuthTiming.part,
      rise: rise,
      child: child,
    );
  }
}
