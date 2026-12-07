import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

/// A quantity with its sign: "+151" (IN, forest green) or "−20" (OUT, red).
///
/// This is the ONLY place in the app where green/red are used for
/// IN/OUT. The sign (+ / −) is always written, so the number is still
/// understood without the colour.
///
/// A REVERSED transaction is drawn grey with a line through it, so it
/// reads as "cancelled" and never competes with the live numbers.
///
/// HOW to use it:
///   SignedQuantity(direction: tx.direction, quantity: tx.quantity)
///   SignedQuantity(direction: 'IN', quantity: 151, reversed: true)
class SignedQuantity extends StatelessWidget {
  const SignedQuantity({
    super.key,
    required this.direction,
    required this.quantity,
    this.reversed = false,
    this.style,
  });

  final String direction; // 'IN' or 'OUT'
  final int quantity;
  final bool reversed;

  /// Optional bigger / smaller base style, e.g.
  /// `Theme.of(context).textTheme.displaySmall`. Colour is always set here.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final bool isIn = direction == 'IN';
    // "−" is the real minus sign (U+2212): wider and clearer than a hyphen.
    // NumberFormat.decimalPattern() writes 2733 as "2,733": easier to read
    // for the bigger totals of the week and month views.
    final String number = NumberFormat.decimalPattern().format(quantity);
    final String text = isIn ? '+$number' : '−$number';

    // `??` = "use the left side, but if it is null use the right side".
    final TextStyle base = style ?? Theme.of(context).textTheme.titleLarge!;

    return Text(
      text,
      style: base.copyWith(
        fontWeight: FontWeight.bold,
        color: reversed
            ? AppTheme.textColorSecondary
            : (isIn ? AppTheme.successColor : AppTheme.errorColor),
        decoration: reversed ? TextDecoration.lineThrough : null,
        decorationColor: AppTheme.textColorSecondary,
      ),
    );
  }
}
