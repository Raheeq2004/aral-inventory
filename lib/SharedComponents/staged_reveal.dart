import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────
// STAGED REVEAL: "render the page in parts".
//
// The idea: ONE controller counts from 0 to 1 over a few seconds. Every part
// of the page (logo, title, buttons, cards ...) is wrapped in a StagedReveal
// that says "I appear between millisecond A and millisecond B". Because the
// windows start at different times, the parts appear one after another.
//
// This file is shared on purpose: every page will use the same pattern, so
// the whole app opens with the same calm rhythm.
// ─────────────────────────────────────────────────────────────────────────

/// Describes the whole opening: how long it lasts in total.
/// Use it to turn "milliseconds" into the 0..1 numbers a controller uses.
///
///   const timeline = RevealTimeline(3200);
///   controller = AnimationController(vsync: this, duration: timeline.duration);
class RevealTimeline {
  const RevealTimeline(this.totalMs);

  final int totalMs;

  Duration get duration => Duration(milliseconds: totalMs);

  /// 1600 ms of a 3200 ms timeline → 0.5
  double at(int ms) => (ms / totalMs).clamp(0.0, 1.0);
}

/// Fades a child in while sliding it UP a little, inside its own time window.
///
///   animation = the controller that goes 0 → 1
///   begin/end = the part of that 0 → 1 in which THIS child appears
///   rise      = how many pixels it travels upward while appearing
class StagedReveal extends StatelessWidget {
  const StagedReveal({
    super.key,
    required this.animation,
    required this.begin,
    required this.end,
    required this.child,
    this.rise = AppTheme.spaceLg,
  });

  /// The friendly way: say WHEN (in milliseconds) the child starts and HOW
  /// LONG it takes. A `factory` constructor just builds a StagedReveal for us.
  factory StagedReveal.ms({
    Key? key,
    required Animation<double> animation,
    required RevealTimeline timeline,
    required int startMs,
    int durationMs = 800,
    double rise = AppTheme.spaceLg,
    required Widget child,
  }) {
    return StagedReveal(
      key: key,
      animation: animation,
      begin: timeline.at(startMs),
      end: timeline.at(startMs + durationMs),
      rise: rise,
      child: child,
    );
  }

  final Animation<double> animation;
  final double begin;
  final double end;
  final double rise;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // AnimatedBuilder re-runs `builder` on every frame of `animation`, but
    // `child` (passed separately) is built only ONCE: that keeps it cheap.
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        // Turn the controller's 0..1 into THIS child's own 0..1, then ease it
        // so it starts quickly and settles gently.
        final double t = AppTheme.easeEnter.transform(
          ((animation.value - begin) / (end - begin)).clamp(0.0, 1.0),
        );
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * rise),
            child: child,
          ),
        );
      },
    );
  }
}
