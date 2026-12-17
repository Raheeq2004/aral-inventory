import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:vibration/vibration.dart';

// ─────────────────────────────────────────────────────────────────────────
// AppHaptics: the phone's vibration, in ONE place.
//
// WHY this file exists:
//   `HapticFeedback` (built into Flutter) only plays the phone's "touch
//   feedback" tick, and many phones (Samsung especially) switch that off in
//   Settings, so the stock keeper felt NOTHING. Here we ask the phone's
//   vibration motor directly (package `vibration`), which works even when
//   touch feedback is off. If that is not possible (a computer, a browser
//   without vibration), we fall back to the old `HapticFeedback`, and if even
//   that fails we stay silent. Vibration must NEVER crash the app.
//
// The three feelings (the screens only say WHICH one, never how long):
//   scanned() → a tiny tick:      "I saw the code"
//   success() → a short, quiet buzz: "done" (code accepted / transaction saved)
//   error()   → two firm buzzes:  "it did NOT work" (stronger than success,
//                                  so the keeper can tell them apart by feel)
//
// To make everything softer or stronger, change the numbers below only.
// ─────────────────────────────────────────────────────────────────────────

class AppHaptics {
  const AppHaptics._(); // nobody creates an object: only static methods

  // Milliseconds / strength (1 = weakest … 255 = strongest).
  static const int _scannedMs = 30;
  static const int _scannedStrength = 80;
  static const int _successMs = 70;
  static const int _successStrength = 130;

  /// error(): wait 0 ms, buzz 110 ms, pause 70 ms, buzz 110 ms (full strength).
  static const List<int> _errorPattern = [0, 110, 70, 110];

  // Asked once and remembered (the answer never changes on one phone).
  static bool? _hasVibrator;

  static void scanned() => unawaited(
    _run(
      ms: _scannedMs,
      strength: _scannedStrength,
      fallback: HapticFeedback.selectionClick,
    ),
  );

  static void success() => unawaited(
    _run(
      ms: _successMs,
      strength: _successStrength,
      fallback: HapticFeedback.mediumImpact,
    ),
  );

  static void error() => unawaited(
    _run(pattern: _errorPattern, fallback: HapticFeedback.heavyImpact),
  );

  /// Plays one vibration; any problem → the fallback, then silence.
  static Future<void> _run({
    int ms = 0,
    int strength = 128,
    List<int>? pattern,
    required Future<void> Function() fallback,
  }) async {
    try {
      _hasVibrator ??= (await Vibration.hasVibrator()) == true;
      if (_hasVibrator != true) {
        await fallback();
        return;
      }
      if (pattern != null) {
        await Vibration.vibrate(pattern: pattern);
      } else {
        await Vibration.vibrate(duration: ms, amplitude: strength);
      }
    } catch (e) {
      // e.g. a computer or a browser with no vibration motor
      debugPrint('Vibration not available: $e');
      try {
        await fallback();
      } catch (_) {
        // stay silent
      }
    }
  }
}
