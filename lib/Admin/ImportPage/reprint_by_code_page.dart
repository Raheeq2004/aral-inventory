import 'dart:async';

import 'package:aral_project/Admin/ImportPage/label_item.dart';
import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/SharedComponents/offline_banner.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_badge.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ─────────────────────────────────────────────────────────────────────────
// "Reprint labels" page: the admin TYPES the item code and the length of
// each item he wants a label for. Item code + length is what tells two items
// apart (the importer uses the same rule), so nothing else is needed.
//
// How it works:
//   • one card per item: two fields (Item code, Length) and a status line;
//   • when both fields are filled, the page looks the item up in Firebase
//     (only the rows with that code, NOT the whole table) and shows
//     "ITM-1203 · 4.5 m · SL" or "Not found";
//   • "Add another item" adds a card, as many as the admin wants;
//   • the bottom button returns the items that were found.
//
// The page does not know Firebase: it receives a `lookup` function. This
// keeps the page simple and testable.
// ─────────────────────────────────────────────────────────────────────────

/// "Give me the items that have this code." (A function type = a name for
/// the shape of a function, so we can pass functions around as values.)
typedef ItemLookup = Future<List<ItemRow>> Function(String code);

/// What one card is showing right now.
enum _Check { empty, checking, found, notFound, badLength, failed }

/// Everything ONE card remembers. A plain class (not a widget): the page
/// keeps a list of these and draws one card for each.
class _Entry {
  final TextEditingController code = TextEditingController();
  final TextEditingController length = TextEditingController();

  _Check state = _Check.empty;
  List<ItemRow> matches = const []; // the items found for this card
  String failedText = ''; // used when state == failed

  // Every lookup gets a new number. If the admin changes the fields while a
  // lookup is still running, the old answer arrives with an old number and
  // is ignored (so a slow answer can never overwrite a newer one).
  int ticket = 0;
  Timer? timer; // waits a moment after typing before asking Firebase

  void dispose() {
    timer?.cancel();
    code.dispose();
    length.dispose();
  }
}

class ReprintByCodePage extends StatefulWidget {
  const ReprintByCodePage({super.key, required this.lookup});

  final ItemLookup lookup;

  @override
  State<ReprintByCodePage> createState() => _ReprintByCodePageState();
}

class _ReprintByCodePageState extends State<ReprintByCodePage> {
  final List<_Entry> _entries = [_Entry()];

  // Answers already received, by code. Typing a new length for the same code
  // does not ask Firebase again.
  final Map<String, List<ItemRow>> _byCode = {};

  @override
  void dispose() {
    for (final e in _entries) {
      e.dispose();
    }
    super.dispose();
  }

  // ───────────────────────── reading the fields ─────────────────────────

  /// "4.5" or "4,5" → 4.5. Returns null when it is not a positive number.
  double? _parseLength(String text) {
    final v = double.tryParse(text.trim().replaceAll(',', '.'));
    if (v == null || v <= 0) return null;
    return v;
  }

  /// The importer treats two lengths as the same item when they are equal
  /// to 1 mm, so we compare millimetres (whole numbers) and not doubles.
  int _mm(double metres) => (metres * 1000).round();

  // ───────────────────────── typing → lookup ─────────────────────────

  /// Called on every change of a field of [e].
  void _onChanged(_Entry e) {
    e.timer?.cancel();
    e.ticket++; // any lookup still running for this card is now outdated

    final code = e.code.text.trim();
    final lengthText = e.length.text.trim();

    if (code.isEmpty && lengthText.isEmpty) {
      setState(() {
        e.state = _Check.empty;
        e.matches = const [];
      });
      return;
    }
    if (code.isEmpty || lengthText.isEmpty) {
      // One field is still empty: nothing to look up yet.
      setState(() {
        e.state = _Check.empty;
        e.matches = const [];
      });
      return;
    }
    if (_parseLength(lengthText) == null) {
      setState(() {
        e.state = _Check.badLength;
        e.matches = const [];
      });
      return;
    }

    setState(() => e.state = _Check.checking);
    // Wait 0.7 s after the last key press, so we do not ask Firebase for
    // every single letter.
    e.timer = Timer(const Duration(milliseconds: 700), () => _lookup(e));
  }

  /// "Done" on the keyboard: do not wait, look up now.
  void _onSubmitted(_Entry e) {
    if (e.state != _Check.checking) return;
    e.timer?.cancel();
    _lookup(e);
  }

  Future<void> _lookup(_Entry e) async {
    final ticket = ++e.ticket;
    final code = e.code.text.trim().toUpperCase();
    final length = _parseLength(e.length.text);
    if (code.isEmpty || length == null) return;

    // Looking up needs the internet.
    if (!ConnectivityService.instance.isOnline.value) {
      setState(() {
        e.state = _Check.failed;
        e.failedText = 'Needs internet';
      });
      return;
    }

    try {
      // `??` = "use the saved answer, and only if there is none, ask".
      final rows = _byCode[code] ?? await widget.lookup(code);
      _byCode[code] = rows;

      // The screen may be gone, or the admin may have typed something new
      // while we waited: then this answer is old, so ignore it.
      if (!mounted || ticket != e.ticket) return;

      final wanted = _mm(length);
      final found = rows
          .where((r) => r.id != null && _mm(r.length) == wanted)
          .toList();
      setState(() {
        e.matches = found;
        e.state = found.isEmpty ? _Check.notFound : _Check.found;
      });
    } catch (_) {
      if (!mounted || ticket != e.ticket) return;
      setState(() {
        e.state = _Check.failed;
        e.failedText = 'Could not check. Try again.';
      });
    }
  }

  // ───────────────────────── add / remove cards ─────────────────────────

  void _addEntry() => setState(() => _entries.add(_Entry()));

  void _removeEntry(_Entry e) {
    setState(() {
      _entries.remove(e);
      if (_entries.isEmpty) _entries.add(_Entry()); // never zero cards
    });
    // The text fields are still on screen during this frame, so the
    // controllers are thrown away AFTER it (disposing them now would crash).
    WidgetsBinding.instance.addPostFrameCallback((_) => e.dispose());
  }

  // ───────────────────────── the result ─────────────────────────

  /// Every item found, once each (the same item typed twice = one label).
  List<ItemRow> get _foundItems {
    final seen = <int>{};
    final out = <ItemRow>[];
    for (final e in _entries) {
      if (e.state != _Check.found) continue;
      for (final row in e.matches) {
        // `Set.add` returns false when the id was already there.
        if (seen.add(row.id!)) out.add(row);
      }
    }
    return out;
  }

  int get _notFoundCount =>
      _entries.where((e) => e.state == _Check.notFound).length;

  bool get _anyChecking => _entries.any((e) => e.state == _Check.checking);

  void _submit() => Navigator.of(context).pop(_foundItems);

  // ───────────────────────── the page ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final found = _foundItems.length;
    final skipped = _notFoundCount;

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: const Text('Reprint labels'),
        actions: const [ConnectivityBadge(), SizedBox(width: 12)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.spaceLg),
        // Tapping the list (not a field) closes the keyboard.
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          // The shared yellow banner, only while the phone is offline.
          ValueListenableBuilder<bool>(
            valueListenable: ConnectivityService.instance.isOnline,
            builder: (context, online, _) {
              if (online) return const SizedBox.shrink();
              return const OfflineBanner(
                message: 'Finding items needs the internet, so connect first.',
              );
            },
          ),
          Text('Type the item code and length.', style: text.bodyMedium),
          const SizedBox(height: AppTheme.spaceMd),

          for (final e in _entries) ...[
            // The key ties each card to its entry. Without it, removing a
            // card in the middle would move the typed text to a neighbour.
            _EntryCard(
              key: ObjectKey(e),
              entry: e,
              canRemove: _entries.length > 1,
              onChanged: () => _onChanged(e),
              onSubmitted: () => _onSubmitted(e),
              onRemove: () => _removeEntry(e),
            ),
            const SizedBox(height: AppTheme.spaceMd),
          ],

          // The theme's outlined (green) button.
          SizedBox(
            height: AppTheme.controlHeight,
            child: OutlinedButton.icon(
              onPressed: _addEntry,
              icon: const Icon(Icons.add_rounded, size: AppTheme.iconMd),
              label: const Text('Add another item'),
            ),
          ),
        ],
      ),

      // As the Scaffold's bottom bar, so it stays above the keyboard
      // and snackbars float above it.
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppTheme.surfaceColor,
          border: Border(top: BorderSide(color: AppTheme.borderColor)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.spaceLg,
              AppTheme.spaceMd,
              AppTheme.spaceLg,
              AppTheme.spaceLg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (skipped > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppTheme.spaceSm),
                    child: Text(
                      skipped == 1
                          ? '1 not found · it will be skipped'
                          : '$skipped not found · they will be skipped',
                      textAlign: TextAlign.center,
                      style: text.bodySmall,
                    ),
                  ),
                SizedBox(
                  height: AppTheme.controlHeight,
                  child: FilledButton(
                    // null = greyed out by the theme: nothing found yet, or
                    // a lookup is still running.
                    onPressed: (found > 0 && !_anyChecking) ? _submit : null,
                    child: Text(
                      found == 0
                          ? 'Make labels'
                          : found == 1
                          ? 'Make a label for 1 item'
                          : 'Make labels for $found items',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// ONE card: the two fields + the status line.
// Stateless: all its state lives in the [_Entry] (the page redraws it).
// ─────────────────────────────────────────────────────────────────────────
class _EntryCard extends StatelessWidget {
  const _EntryCard({
    super.key,
    required this.entry,
    required this.canRemove,
    required this.onChanged,
    required this.onSubmitted,
    required this.onRemove,
  });

  final _Entry entry;
  final bool canRemove;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    // A red outline for problems (the app's rule: outline, never a red fill).
    final bool problem =
        entry.state == _Check.notFound ||
        entry.state == _Check.badLength ||
        entry.state == _Check.failed;

    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceMd),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: AppTheme.borderRadiusMd,
        border: Border.all(
          color: problem ? AppTheme.errorColor : AppTheme.borderColor,
          width: problem ? AppTheme.borderMedium : AppTheme.borderThin,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // `flex` = the share of the row. Code gets 3 parts, length 2.
              Expanded(
                flex: 3,
                child: TextField(
                  controller: entry.code,
                  decoration: const InputDecoration(labelText: 'Item code'),
                  // Codes are saved in capitals, so type in capitals.
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.next, // jumps to Length
                  onChanged: (_) => onChanged(),
                ),
              ),
              const SizedBox(width: AppTheme.spaceSm),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: entry.length,
                  decoration: const InputDecoration(labelText: 'Length (m)'),
                  // A keyboard with digits and a decimal point.
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  // Only digits, "." and "," can be typed.
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => onChanged(),
                  onSubmitted: (_) => onSubmitted(),
                ),
              ),
              if (canRemove)
                IconButton(
                  tooltip: 'Remove',
                  onPressed: onRemove,
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
          _Status(entry: entry),
        ],
      ),
    );
  }
}

/// The line under the fields: checking / found / not found / problem.
class _Status extends StatelessWidget {
  const _Status({required this.entry});

  final _Entry entry;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    // A small helper: icon + text on one line.
    Widget line(IconData icon, String message, Color color) => Padding(
      padding: const EdgeInsets.only(top: AppTheme.spaceSm),
      child: Row(
        children: [
          Icon(icon, size: AppTheme.iconSm, color: color),
          const SizedBox(width: AppTheme.spaceSm),
          Expanded(
            child: Text(
              message,
              style: text.bodyMedium?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );

    switch (entry.state) {
      case _Check.empty:
        return const SizedBox.shrink(); // draws nothing

      case _Check.checking:
        return Padding(
          padding: const EdgeInsets.only(top: AppTheme.spaceSm),
          child: Row(
            children: [
              const SizedBox(
                width: AppTheme.iconSm,
                height: AppTheme.iconSm,
                child: CircularProgressIndicator(
                  strokeWidth: AppTheme.borderMedium,
                ),
              ),
              const SizedBox(width: AppTheme.spaceSm),
              Text('Checking…', style: text.bodyMedium),
            ],
          ),
        );

      case _Check.found:
        // Normally ONE line. Two or more only if the database really holds
        // two items with the same code and length.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final row in entry.matches)
              // fromRow gives the label text: "ITM-1203" and "4.5 m · SL".
              if (LabelItem.fromRow(row) case final item?)
                line(
                  Icons.check_circle_outline_rounded,
                  '${item.qrText} · ${item.lengthAndColor}',
                  AppTheme.primaryColor,
                ),
          ],
        );

      case _Check.notFound:
        return line(
          Icons.error_outline_rounded,
          'Not found',
          AppTheme.errorColor,
        );

      case _Check.badLength:
        return line(
          Icons.error_outline_rounded,
          'Enter the length, like 4.5',
          AppTheme.errorColor,
        );

      case _Check.failed:
        return line(
          Icons.error_outline_rounded,
          entry.failedText,
          AppTheme.errorColor,
        );
    }
  }
}