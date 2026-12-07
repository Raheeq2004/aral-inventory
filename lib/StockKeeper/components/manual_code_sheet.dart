import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// "Can't scan? Enter code manually" — LOCATION version (Step 2).
/// (The product version is product_entry_sheet.dart.)
///
/// Returns the typed code (trimmed, upper-case), or null on Cancel.
///
/// Usage:
///   final code = await showManualCodeSheet(
///     context,
///     title: 'Enter location code',
///     label: 'Location code',
///     icon: Icons.location_on_outlined,
///     hint: 'WH1-B3-02',
///   );
///
/// Fewer words than before: the grey "Type the code printed on the label"
/// line is gone — the label and the hint already say it.
Future<String?> showManualCodeSheet(
  BuildContext context, {
  required String title,
  required String label,
  required IconData icon,
  required String hint,
}) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    // isScrollControlled: the sheet can move up with the keyboard.
    isScrollControlled: true,
    builder: (context) =>
        _ManualCodeSheet(title: title, label: label, icon: icon, hint: hint),
  );
}

class _ManualCodeSheet extends StatefulWidget {
  const _ManualCodeSheet({
    required this.title,
    required this.label,
    required this.icon,
    required this.hint,
  });

  final String title;
  final String label;
  final IconData icon;
  final String hint;

  @override
  State<_ManualCodeSheet> createState() => _ManualCodeSheetState();
}

class _ManualCodeSheetState extends State<_ManualCodeSheet> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _confirm() {
    final code = _ctrl.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _error = 'Enter a code');
      return; // stay open until there's something to look up
    }
    Navigator.pop(context, code); // → result of showManualCodeSheet
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    // viewInsets.bottom = the keyboard's height. Adding it as padding
    // pushes the sheet up so the keyboard never covers the field.
    final keyboard = MediaQuery.of(context).viewInsets.bottom;

    // SafeArea(top: false) = also keep away from the phone's OWN bottom
    // bar (the ||| ○ < buttons / gesture bar). Without it, the buttons
    // were drawn UNDER that bar → taps went to the phone, not to us.
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppTheme.spaceXl,
          0,
          AppTheme.spaceXl,
          AppTheme.spaceLg + keyboard,
        ),
        // Scrolls (instead of overflowing) on a small phone with the
        // keyboard open.
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title, style: text.titleLarge),
              const SizedBox(height: AppTheme.spaceMd),
              Text(widget.label, style: text.labelLarge),
              const SizedBox(height: AppTheme.spaceXs + 2),
              // The hint is GRAY (set once in the theme); what the keeper
              // types is dark.
              TextField(
                controller: _ctrl,
                autofocus: true, // keyboard opens straight away
                textCapitalization: TextCapitalization.characters, // CAPITALS
                textInputAction: TextInputAction.done, // "Done" key
                onSubmitted: (_) => _confirm(), // pressing "Done" = Confirm
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: InputDecoration(
                  prefixIcon: Icon(widget.icon),
                  hintText: widget.hint,
                  errorText: _error,
                ),
              ),
              const SizedBox(height: AppTheme.spaceLg),
              // Two equal buttons side by side: Cancel (outlined) and
              // Confirm (the theme's green button). Both 48 px tall.
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () =>
                          Navigator.pop(context), // null = cancelled
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: AppTheme.spaceMd),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _confirm,
                      icon: const Icon(Icons.check, size: AppTheme.iconMd),
                      label: const Text('Confirm'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
