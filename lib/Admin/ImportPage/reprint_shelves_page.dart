import 'dart:async';

import 'package:aral_project/Admin/ImportPage/import_widgets.dart';
import 'package:aral_project/SharedComponents/offline_banner.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_badge.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────
// "Reprint shelf labels" page: the admin PICKS the shelves he wants a new
// sticker for (a lost or damaged one), instead of printing all of them.
//
//   Warehouse  → one of them (WH1, WH2...)
//   Rack       → All, or one rack (A1, A2...)
//   Shelf      → All, or one or more shelves (only after a rack is chosen)
//
// Example: a lost sticker → WH1, A1, shelf 03 → exactly ONE label.
//
// The page does not know Firebase: it receives a `loadCodes` function that
// returns every shelf code ("WH1-A1-01"...). It returns the picked codes.
// ─────────────────────────────────────────────────────────────────────────
class ReprintShelvesPage extends StatefulWidget {
  const ReprintShelvesPage({super.key, required this.loadCodes});

  /// "Give me every shelf code that is in the system."
  final Future<List<String>> Function() loadCodes;

  @override
  State<ReprintShelvesPage> createState() => _ReprintShelvesPageState();
}

class _ReprintShelvesPageState extends State<ReprintShelvesPage> {
  /// warehouse → rack → shelves:  {WH1: {A1: [01, 02, ...], A2: [...]}, ...}
  /// Built once from the codes ("WH1-A1-01" splits into 3 parts).
  Map<String, Map<String, List<String>>> _tree = const {};

  bool _loading = true;
  String? _error;

  String? _warehouse; // always set once the shelves are loaded
  String? _rack; // null = All racks
  final Set<String> _shelves = {}; // empty = All shelves of the rack

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final codes = await widget.loadCodes().timeout(
        const Duration(seconds: 30),
      );

      final tree = <String, Map<String, List<String>>>{};
      for (final code in codes) {
        final parts = code.split('-');
        if (parts.length != 3) continue; // not a shelf code: ignore it
        final racks = tree.putIfAbsent(parts[0], () => <String, List<String>>{});
        racks.putIfAbsent(parts[1], () => <String>[]).add(parts[2]);
      }
      // Shelves in order: 01, 02, 03...
      for (final racks in tree.values) {
        for (final shelves in racks.values) {
          shelves.sort();
        }
      }

      if (!mounted) return; // the page was closed while we were loading
      final warehouses = tree.keys.toList()..sort(_natural);
      setState(() {
        _tree = tree;
        _warehouse = warehouses.isEmpty ? null : warehouses.first;
        _rack = null;
        _shelves.clear();
        _loading = false;
        if (tree.isEmpty) {
          _error = 'There are no shelves in the system yet. Import them first.';
        }
      });
    } on TimeoutException {
      _fail('Loading the shelves took too long. Check your connection.');
    } catch (_) {
      _fail('Could not load the shelves. Check your connection.');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = message;
    });
  }

  // ---------- sorting: A2 before A10, WH2 before WH10 ----------

  /// Splits "A10" into the letters ("A") and the number (10).
  static (String, int) _parts(String s) {
    final m = RegExp(r'^([A-Z]*)(\d*)').firstMatch(s);
    return (m?.group(1) ?? '', int.tryParse(m?.group(2) ?? '') ?? 0);
  }

  static int _natural(String a, String b) {
    final (letterA, numberA) = _parts(a);
    final (letterB, numberB) = _parts(b);
    final byLetters = letterA.compareTo(letterB);
    return byLetters != 0 ? byLetters : numberA.compareTo(numberB);
  }

  // ---------- what the admin picked ----------

  List<String> get _warehouses => _tree.keys.toList()..sort(_natural);

  /// The racks of the chosen warehouse.
  List<String> get _racks {
    final racks = _tree[_warehouse]?.keys.toList() ?? <String>[];
    return racks..sort(_natural);
  }

  /// The shelves of the chosen rack (empty while "All racks" is chosen).
  List<String> get _rackShelves {
    final rack = _rack;
    if (rack == null) return const [];
    return _tree[_warehouse]?[rack] ?? const [];
  }

  /// The codes that match the choice, in order: WH1-A1-01, WH1-A1-02...
  List<String> get _picked {
    final warehouse = _warehouse;
    final racks = _tree[warehouse];
    if (warehouse == null || racks == null) return const [];

    final rack = _rack;
    final rackNames = rack == null ? _racks : [rack];
    return [
      for (final r in rackNames)
        for (final s in racks[r] ?? const <String>[])
          if (_shelves.isEmpty || _shelves.contains(s)) '$warehouse-$r-$s',
    ];
  }

  void _pickWarehouse(String warehouse) => setState(() {
    _warehouse = warehouse;
    _rack = null; // the racks belong to the warehouse: start again
    _shelves.clear();
  });

  void _pickRack(String? rack) => setState(() {
    _rack = rack;
    _shelves.clear(); // the shelves belong to the rack: start again
  });

  void _toggleShelf(String shelf) => setState(() {
    // Add it, or remove it when it is already picked.
    if (!_shelves.remove(shelf)) _shelves.add(shelf);
  });

  // ---------- the page ----------

  @override
  Widget build(BuildContext context) {
    final picked = _picked;

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: const Text('Reprint shelf labels'),
        actions: const [ConnectivityBadge(), SizedBox(width: 12)],
      ),
      body: _body(picked),
      bottomNavigationBar: _bottomBar(picked),
    );
  }

  Widget _body(List<String> picked) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final TextTheme text = Theme.of(context).textTheme;

    // The load failed (or there is nothing to pick from): the message and a
    // button to try again.
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(AppTheme.spaceLg),
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: ConnectivityService.instance.isOnline,
            builder: (context, online, _) {
              if (online) return const SizedBox.shrink();
              return const OfflineBanner(
                message: 'Loading the shelves needs the internet.',
              );
            },
          ),
          ImportBanner(text: _error!),
          const SizedBox(height: AppTheme.spaceMd),
          OutlinedButton(onPressed: _load, child: const Text('Try again')),
        ],
      );
    }

    final shelves = _rackShelves;
    // "10 shelves · WH1-A1-01 to WH1-A1-10"
    final summary = picked.isEmpty
        ? 'No shelves match.'
        : picked.length == 1
        ? '1 shelf · ${picked.first}'
        : '${picked.length} shelves · ${picked.first} to ${picked.last}';

    return ListView(
      padding: const EdgeInsets.all(AppTheme.spaceLg),
      children: [
        Text('Warehouse', style: text.titleMedium),
        const SizedBox(height: AppTheme.spaceSm),
        Wrap(
          spacing: AppTheme.spaceSm,
          runSpacing: AppTheme.spaceSm,
          children: [
            for (final w in _warehouses)
              _PickChip(
                label: w,
                selected: w == _warehouse,
                onTap: () => _pickWarehouse(w),
              ),
          ],
        ),
        const SizedBox(height: AppTheme.spaceLg),

        Text('Rack', style: text.titleMedium),
        const SizedBox(height: AppTheme.spaceSm),
        Wrap(
          spacing: AppTheme.spaceSm,
          runSpacing: AppTheme.spaceSm,
          children: [
            _PickChip(
              label: 'All',
              selected: _rack == null,
              onTap: () => _pickRack(null),
            ),
            for (final r in _racks)
              _PickChip(
                label: r,
                selected: r == _rack,
                onTap: () => _pickRack(r),
              ),
          ],
        ),
        const SizedBox(height: AppTheme.spaceLg),

        // Single shelves can be picked only after a rack is chosen.
        Text('Shelf', style: text.titleMedium),
        const SizedBox(height: AppTheme.spaceSm),
        if (_rack == null)
          Text('Choose a rack to pick single shelves.', style: text.bodyMedium)
        else
          Wrap(
            spacing: AppTheme.spaceSm,
            runSpacing: AppTheme.spaceSm,
            children: [
              _PickChip(
                label: 'All',
                selected: _shelves.isEmpty,
                onTap: () => setState(_shelves.clear), // none picked = All
              ),
              for (final s in shelves)
                _PickChip(
                  label: s,
                  selected: _shelves.contains(s),
                  onTap: () => _toggleShelf(s),
                ),
            ],
          ),
        const SizedBox(height: AppTheme.spaceLg),

        ImportCard(
          padding: const EdgeInsets.all(AppTheme.spaceMd),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline,
                size: AppTheme.iconMd,
                color: AppTheme.textColorSecondary,
              ),
              const SizedBox(width: AppTheme.spaceMd),
              Expanded(child: Text(summary, style: text.bodyMedium)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bottomBar(List<String> picked) {
    // Nothing to make while loading, or when the choice matches no shelf.
    final canMake = !_loading && _error == null && picked.isNotEmpty;

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceColor,
        border: Border(top: BorderSide(color: AppTheme.borderColor)),
      ),
      // SafeArea keeps the button above the phone's gesture bar.
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.spaceLg,
            AppTheme.spaceMd,
            AppTheme.spaceLg,
            AppTheme.spaceLg,
          ),
          child: SizedBox(
            height: AppTheme.controlHeight,
            child: FilledButton.icon(
              // null = greyed out by the theme.
              onPressed: canMake
                  ? () => Navigator.of(context).pop(picked)
                  : null,
              icon: const Icon(Icons.qr_code_2_rounded, size: AppTheme.iconMd),
              label: Text(
                picked.length > 1
                    ? 'Make ${picked.length} labels'
                    : 'Make label',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// One choice button (WH1, A1, 03...).
// Selected = light-green fill + green outline (the app-wide "selected" look).
// ─────────────────────────────────────────────────────────────────────────
class _PickChip extends StatelessWidget {
  const _PickChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = StadiumBorder(
      side: BorderSide(
        color: selected ? AppTheme.primaryColor : AppTheme.borderColor,
        width: selected ? AppTheme.borderMedium : AppTheme.borderThin,
      ),
    );
    return Material(
      color: selected ? AppTheme.secondaryContainer : AppTheme.surfaceColor,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spaceLg,
            vertical: AppTheme.spaceSm,
          ),
          // The words stay dark; only the box shows what is selected.
          child: Text(label, style: Theme.of(context).textTheme.labelLarge),
        ),
      ),
    );
  }
}