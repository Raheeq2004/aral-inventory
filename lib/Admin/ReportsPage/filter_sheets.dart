import 'package:aral_project/Admin/ReportsPage/location_tree.dart';
import 'package:aral_project/Admin/ReportsPage/report_filters.dart';
import 'package:aral_project/Admin/ReportsPage/report_widgets.dart';
import 'package:aral_project/SharedComponents/formatters.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// How many rows the draft filters would give.
/// null = not known yet (older transactions are still loading, fix 2.6).
typedef CountFor = int? Function(ReportFilters draft);

/// "12 rows", or "…" while the number is not known yet.
String _countText(int? n) => n == null ? '…' : rowsText(n);

/// [refreshOn] = redraw the sheet whenever this changes (the transactions
/// list), so the count on the button updates when older ones arrive.
Future<ReportFilters?> _showSheet(
  BuildContext context,
  WidgetBuilder builder, {
  Listenable? refreshOn,
}) {
  return showModalBottomSheet<ReportFilters>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surfaceColor,
    builder: refreshOn == null
        ? builder
        : (ctx) => ListenableBuilder(
            listenable: refreshOn,
            builder: (ctx, _) => builder(ctx),
          ),
  );
}

Future<ReportFilters?> showPeriodSheet(
  BuildContext context, {
  required ReportFilters filters,
  required CountFor countFor,
  Listenable? refreshOn,
}) => _showSheet(
  context,
  (_) => _PeriodSheet(filters: filters, countFor: countFor),
  refreshOn: refreshOn,
);

Future<ReportFilters?> showLocationSheet(
  BuildContext context, {
  required ReportFilters filters,
  required LocationTree tree,
  required CountFor countFor,
  Listenable? refreshOn,
}) => _showSheet(
  context,
  (_) => _LocationSheet(filters: filters, tree: tree, countFor: countFor),
  refreshOn: refreshOn,
);

Future<ReportFilters?> showLengthFinishSheet(
  BuildContext context, {
  required ReportFilters filters,
  required List<double> lengths,
  required List<String> finishes,
  required CountFor countFor,
  Listenable? refreshOn,
}) => _showSheet(
  context,
  (_) => _LengthFinishSheet(
    filters: filters,
    lengths: lengths,
    finishes: finishes,
    countFor: countFor,
  ),
  refreshOn: refreshOn,
);

Future<ReportFilters?> showWorkerSheet(
  BuildContext context, {
  required ReportFilters filters,
  required List<String> workers,
  required CountFor countFor,
  // stored id -> name to SHOW. The filter still keeps the id.
  Map<String, String> names = const {},
  Listenable? refreshOn,
}) => _showSheet(
  context,
  (_) => _WorkerSheet(
    filters: filters,
    workers: workers,
    names: names,
    countFor: countFor,
  ),
  refreshOn: refreshOn,
);

// ---------------------------------------------------------------------
// small pieces shared by the sheets
// (colours, sizes and fonts all come from AppTheme / the text theme)
// ---------------------------------------------------------------------

/// Scrollable column that lifts above the keyboard.
class _Shell extends StatelessWidget {
  const _Shell({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        // + the phone's bottom inset (back / home buttons) + a little extra,
        // so the last button is never hidden behind them
        padding: EdgeInsets.fromLTRB(
          AppTheme.spaceLg,
          0,
          AppTheme.spaceLg,
          AppTheme.spaceLg +
              MediaQuery.paddingOf(context).bottom +
              AppTheme.spaceMd,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

/// The top line of a sheet: [back arrow] title ........ green action.
class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    this.actionLabel = 'Reset',
    this.onAction,
    this.onBack,
  });

  final String title;
  final String actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spaceXs),
      child: Row(
        children: [
          if (onBack != null)
            IconButton(
              onPressed: onBack,
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          if (onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.primaryColor,
              ),
              child: Text(actionLabel),
            ),
        ],
      ),
    );
  }
}

/// A small grey title above a group ("Warehouse", "Length").
class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      top: AppTheme.spaceMd,
      bottom: AppTheme.spaceSm,
    ),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}

/// One line of a single-choice list (green check = current choice).
class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.label,
    required this.selected,
    required this.onTap,
    this.chevron = false,
  });

  final String label;
  final bool selected;
  final bool chevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceMd),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppTheme.borderColor)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: selected
                      ? text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)
                      : text.bodyLarge,
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_rounded,
                  size: AppTheme.iconMd,
                  color: AppTheme.primaryColor,
                )
              else if (chevron)
                const Icon(
                  Icons.chevron_right,
                  size: AppTheme.iconMd,
                  color: AppTheme.textColorSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A box that looks like a field and opens something when tapped.
class _FieldButton extends StatelessWidget {
  const _FieldButton({
    required this.text,
    required this.filled,
    required this.enabled,
    required this.onTap,
  });

  final String text;
  final bool filled; // a value is chosen (not "All …")
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    return Material(
      color: enabled ? AppTheme.surfaceColor : AppTheme.backgroundColor,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: AppTheme.borderRadiusMd,
        side: BorderSide(color: AppTheme.borderColor),
      ),
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTheme.controlHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceMd),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    style: filled
                        ? style.bodyLarge?.copyWith(fontWeight: FontWeight.w600)
                        : style.bodyMedium,
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: AppTheme.iconMd,
                  color: enabled
                      ? AppTheme.textColorSecondary
                      : AppTheme.greyColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A tile of the rack / shelf grids. Selected = soft green + green border.
class _GridTile extends StatelessWidget {
  const _GridTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppTheme.secondaryContainer : AppTheme.surfaceColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppTheme.borderRadiusMd,
          side: BorderSide(
            color: selected ? AppTheme.primaryColor : AppTheme.borderColor,
            width: selected ? AppTheme.borderMedium : AppTheme.borderThin,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: selected
                    ? AppTheme.onSecondaryContainer
                    : AppTheme.textColorPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// PERIOD  (screens 3 and 4)
// =====================================================================
class _PeriodSheet extends StatefulWidget {
  const _PeriodSheet({required this.filters, required this.countFor});
  final ReportFilters filters;
  final CountFor countFor;

  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  bool _custom = false; // showing the From / To pickers
  late DateTime _from;
  late DateTime _to;

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    final range = widget.filters.customRange;
    final now = DateTime.now();
    _from = range?.start ?? DateTime(now.year, now.month);
    _to = range?.end ?? _today;
    if (_to.isAfter(_today)) _to = _today;
    if (_from.isAfter(_to)) _from = _to;
  }

  void _resetToDefault() => Navigator.of(context).pop(
    widget.filters.copyWith(period: ReportPeriod.thisMonth, customRange: null),
  );

  Future<void> _pickFrom() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _from,
      firstDate: DateTime(2020),
      lastDate: _to, // "From" can't be after "To"
    );
    if (d != null) setState(() => _from = d);
  }

  Future<void> _pickTo() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _to,
      firstDate: _from, // "To" can't be before "From"
      lastDate: _today, // ...or after today
    );
    if (d != null) setState(() => _to = d);
  }

  @override
  Widget build(BuildContext context) {
    return _custom ? _customView() : _listView();
  }

  Widget _listView() {
    final current = widget.filters.period;
    return _Shell(
      children: [
        _Header(title: 'Period', onAction: _resetToDefault),
        for (final p in ReportPeriod.values)
          _OptionRow(
            label: kPeriodLabels[p]!,
            selected: p == current,
            chevron: p == ReportPeriod.custom,
            onTap: () {
              if (p == ReportPeriod.custom) {
                setState(() => _custom = true);
              } else {
                // single choice: applies on tap and closes
                Navigator.of(context)
                    .pop(widget.filters.copyWith(period: p, customRange: null));
              }
            },
          ),
      ],
    );
  }

  Widget _customView() {
    final draft = widget.filters.copyWith(
      period: ReportPeriod.custom,
      customRange: DateTimeRange(start: _from, end: _to),
    );
    return _Shell(
      children: [
        _Header(
          title: 'Custom range',
          onBack: () => setState(() => _custom = false),
          onAction: _resetToDefault,
        ),
        Row(
          children: [
            Expanded(
              child: _DateField(label: 'From', date: _from, onTap: _pickFrom),
            ),
            const SizedBox(width: AppTheme.spaceMd),
            Expanded(
              child: _DateField(label: 'To', date: _to, onTap: _pickTo),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.spaceSm),
        Text(
          '“To” can’t be before “From” or after today.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: AppTheme.spaceLg),
        ReportButton(
          onPressed: () => Navigator.of(context).pop(draft),
          label: 'Apply · ${_countText(widget.countFor(draft))}',
        ),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label(label),
        _FieldButton(
          text: fmtDate(date),
          filled: true,
          enabled: true,
          onTap: onTap,
        ),
      ],
    );
  }
}

// =====================================================================
// LOCATION  (screens 7, 7a, 7b, 7c): warehouse -> rack -> shelf
// =====================================================================
enum _LocView { main, racks, shelves }

class _LocationSheet extends StatefulWidget {
  const _LocationSheet({
    required this.filters,
    required this.tree,
    required this.countFor,
  });

  final ReportFilters filters;
  final LocationTree tree;
  final CountFor countFor;

  @override
  State<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends State<_LocationSheet> {
  _LocView _view = _LocView.main;
  String? _wh;
  String? _rack;
  String? _shelf;

  @override
  void initState() {
    super.initState();
    _wh = widget.filters.warehouse;
    _rack = widget.filters.rack;
    _shelf = widget.filters.shelf;
  }

  ReportFilters get _draft =>
      widget.filters.copyWith(warehouse: _wh, rack: _rack, shelf: _shelf);

  void _clearAll() => setState(() {
    _wh = null;
    _rack = null;
    _shelf = null;
  });

  void _back() => setState(() => _view = _LocView.main);

  @override
  Widget build(BuildContext context) {
    switch (_view) {
      case _LocView.main:
        return _mainView();
      case _LocView.racks:
        return _racksView();
      case _LocView.shelves:
        return _shelvesView();
    }
  }

  // ---- 7 / 7c ----
  Widget _mainView() {
    final tree = widget.tree;
    final wh = _wh;
    final rack = _rack;
    return _Shell(
      children: [
        _Header(title: 'Location', onAction: _clearAll),
        const _Label('Warehouse'),
        Wrap(
          spacing: AppTheme.spaceSm,
          runSpacing: AppTheme.spaceSm,
          children: [
            ReportChip(label: 'All', selected: wh == null, onTap: _clearAll),
            for (final w in tree.warehouses)
              ReportChip(
                label: w,
                selected: wh == w,
                // changing the warehouse clears rack and shelf
                onTap: () => setState(() {
                  _wh = w;
                  _rack = null;
                  _shelf = null;
                }),
              ),
          ],
        ),
        _Label(
          wh == null ? 'Rack' : 'Rack · ${tree.racksOf(wh).length} in $wh',
        ),
        _FieldButton(
          text: rack ?? (wh == null ? 'Choose a warehouse first' : 'All racks'),
          filled: rack != null,
          enabled: wh != null,
          onTap: () => setState(() => _view = _LocView.racks),
        ),
        _Label(
          rack == null || wh == null
              ? 'Shelf'
              : 'Shelf · ${tree.shelvesOf(wh, rack).length} in $rack',
        ),
        _FieldButton(
          text:
              _shelf ?? (rack == null ? 'Choose a rack first' : 'All shelves'),
          filled: _shelf != null,
          enabled: rack != null,
          onTap: () => setState(() => _view = _LocView.shelves),
        ),
        if (wh != null && rack != null && _shelf != null) ...[
          const SizedBox(height: AppTheme.spaceMd),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spaceMd,
                vertical: AppTheme.spaceXs,
              ),
              decoration: const BoxDecoration(
                color: AppTheme.primaryContainer,
                borderRadius: AppTheme.borderRadiusSm,
              ),
              child: Text(
                '$wh-$rack-$_shelf',
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: AppTheme.onPrimaryContainer),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppTheme.spaceLg),
        ReportButton(
          onPressed: () => Navigator.of(context).pop(_draft),
          label: 'Show ${_countText(widget.countFor(_draft))}',
        ),
      ],
    );
  }

  // ---- 7a: rack grid (just the rack names: NO shelf counts) ----
  Widget _racksView() {
    final wh = _wh!;
    final groups = <String, List<String>>{};
    for (final r in widget.tree.racksOf(wh)) {
      groups.putIfAbsent(r[0].toUpperCase(), () => []).add(r);
    }
    return _Shell(
      children: [
        _Header(
          title: 'Rack in $wh',
          actionLabel: 'All racks',
          onBack: _back,
          onAction: () => setState(() {
            _rack = null;
            _shelf = null;
            _view = _LocView.main;
          }),
        ),
        for (final g in groups.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTheme.spaceMd),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: AppTheme.spaceXl,
                  height: AppTheme.controlHeight,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      g.key,
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: AppTheme.textColorSecondary),
                    ),
                  ),
                ),
                Expanded(
                  child: Wrap(
                    spacing: AppTheme.spaceSm,
                    runSpacing: AppTheme.spaceSm,
                    children: [
                      for (final r in g.value)
                        SizedBox(
                          width: AppTheme.controlHeight + AppTheme.spaceSm,
                          height: AppTheme.controlHeight,
                          child: _GridTile(
                            label: r,
                            selected: r == _rack,
                            onTap: () => setState(() {
                              if (_rack != r) _shelf = null; // new rack
                              _rack = r;
                              _view = _LocView.main;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ---- 7b: shelf grid ----
  Widget _shelvesView() {
    final wh = _wh!;
    final rack = _rack!;
    final shelves = widget.tree.shelvesOf(wh, rack);
    return _Shell(
      children: [
        _Header(
          title: 'Shelf in $rack',
          actionLabel: 'All shelves',
          onBack: _back,
          onAction: () => setState(() {
            _shelf = null;
            _view = _LocView.main;
          }),
        ),
        // where you are: WH1 > A3 > shelf?
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spaceMd,
            vertical: AppTheme.spaceMd,
          ),
          decoration: BoxDecoration(
            color: AppTheme.backgroundColor,
            borderRadius: AppTheme.borderRadiusMd,
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: AppTheme.iconSm,
                color: AppTheme.primaryColor,
              ),
              const SizedBox(width: AppTheme.spaceXs),
              Text(wh, style: Theme.of(context).textTheme.bodyMedium),
              const Icon(Icons.chevron_right, size: AppTheme.iconSm),
              Text(
                rack,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textColorPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Icon(Icons.chevron_right, size: AppTheme.iconSm),
              Text('shelf?', style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
        const SizedBox(height: AppTheme.spaceMd),
        GridView.count(
          crossAxisCount: 6,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppTheme.spaceSm,
          crossAxisSpacing: AppTheme.spaceSm,
          childAspectRatio: 1.3,
          children: [
            for (final s in shelves)
              _GridTile(
                label: s,
                selected: s == _shelf,
                onTap: () => setState(() {
                  _shelf = s;
                  _view = _LocView.main;
                }),
              ),
          ],
        ),
      ],
    );
  }
}

// =====================================================================
// LENGTH AND FINISH  (screen 8) + the CUSTOM length
// =====================================================================
class _LengthFinishSheet extends StatefulWidget {
  const _LengthFinishSheet({
    required this.filters,
    required this.lengths,
    required this.finishes,
    required this.countFor,
  });

  final ReportFilters filters;
  final List<double> lengths; // the standard chips (static)
  final List<String> finishes;
  final CountFor countFor;

  @override
  State<_LengthFinishSheet> createState() => _LengthFinishSheetState();
}

class _LengthFinishSheetState extends State<_LengthFinishSheet> {
  final TextEditingController _custom = TextEditingController();
  late final List<double> _lengths = [...widget.filters.lengths];
  late final Set<String> _finishes = {...widget.filters.finishes};
  bool _customOpen = false;

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  /// "6.5" or "6,5" -> 6.5.  null if it is not a sensible length.
  static double? _parse(String text) {
    final v = double.tryParse(text.trim().replaceAll(',', '.'));
    if (v == null || v <= 0 || v > 99) return null;
    return v;
  }

  ReportFilters get _draft => widget.filters.copyWith(
    lengths: ([..._lengths]..sort()),
    finishes: _finishes.toList(),
  );

  bool _hasLength(double v) => _lengths.any((x) => sameLength(x, v));

  void _toggleLength(double v) => setState(() {
    if (_hasLength(v)) {
      _lengths.removeWhere((x) => sameLength(x, v));
    } else {
      _lengths.add(v);
    }
  });

  void _toggleFinish(String f) => setState(() {
    if (!_finishes.remove(f)) _finishes.add(f);
  });

  /// Adds the typed length as one more (selected) chip; the box stays open
  /// so several custom lengths can be typed one after the other.
  void _addCustom() {
    final v = _parse(_custom.text);
    if (v == null) return;
    setState(() {
      if (!_hasLength(v)) _lengths.add(v);
      _custom.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final typed = _custom.text.trim();
    final typedOk = _parse(typed) != null;
    // lengths that are not one of the standard chips = typed ones
    final typedLengths =
        _lengths
            .where((l) => !widget.lengths.any((s) => sameLength(s, l)))
            .toList()
          ..sort();

    return _Shell(
      children: [
        _Header(
          title: 'Length and finish',
          onAction: () => setState(() {
            _lengths.clear();
            _finishes.clear();
            _custom.clear();
            _customOpen = false;
          }),
        ),
        Text(
          'You can pick more than one.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const _Label('Length'),
        Wrap(
          spacing: AppTheme.spaceSm,
          runSpacing: AppTheme.spaceSm,
          children: [
            ReportChip(
              label: 'Any',
              selected: _lengths.isEmpty,
              onTap: () => setState(_lengths.clear),
            ),
            for (final l in widget.lengths)
              ReportChip(
                label: fmtLength(l),
                selected: _hasLength(l),
                onTap: () => _toggleLength(l),
              ),
            // typed before: shown as chips too, tap one to remove it
            for (final l in typedLengths)
              ReportChip(
                label: fmtLength(l),
                selected: true,
                onTap: () => _toggleLength(l),
              ),
            ReportChip(
              label: 'Custom',
              selected: _customOpen,
              onTap: () => setState(() => _customOpen = !_customOpen),
            ),
          ],
        ),
        if (_customOpen) ...[
          const SizedBox(height: AppTheme.spaceMd),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _custom,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  decoration: InputDecoration(
                    labelText: 'Custom length',
                    hintText: 'e.g. 6.5',
                    suffixText: 'm',
                    errorText: typed.isNotEmpty && !typedOk
                        ? 'Enter a length like 6.5'
                        : null,
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _addCustom(),
                ),
              ),
              const SizedBox(width: AppTheme.spaceSm),
              ReportButton(
                label: 'Add',
                onPressed: typedOk ? _addCustom : null,
              ),
            ],
          ),
        ],
        const _Label('Finish'),
        Wrap(
          spacing: AppTheme.spaceSm,
          runSpacing: AppTheme.spaceSm,
          children: [
            ReportChip(
              label: 'Any',
              selected: _finishes.isEmpty,
              onTap: () => setState(_finishes.clear),
            ),
            for (final f in widget.finishes)
              ReportChip(
                label: f,
                selected: _finishes.contains(f),
                onTap: () => _toggleFinish(f),
              ),
          ],
        ),
        const SizedBox(height: AppTheme.spaceLg),
        ReportButton(
          onPressed: () => Navigator.of(context).pop(_draft),
          label: 'Show ${_countText(widget.countFor(_draft))}',
        ),
      ],
    );
  }
}

// =====================================================================
// WORKER  (screen 9)
// =====================================================================
class _WorkerSheet extends StatefulWidget {
  const _WorkerSheet({
    required this.filters,
    required this.workers,
    required this.names,
    required this.countFor,
  });

  final ReportFilters filters;
  final List<String> workers;
  final Map<String, String> names;
  final CountFor countFor;

  @override
  State<_WorkerSheet> createState() => _WorkerSheetState();
}

class _WorkerSheetState extends State<_WorkerSheet> {
  String? _worker;

  @override
  void initState() {
    super.initState();
    _worker = widget.filters.worker;
  }

  ReportFilters get _draft => widget.filters.copyWith(worker: _worker);

  @override
  Widget build(BuildContext context) {
    return _Shell(
      children: [
        _Header(
          title: 'Worker',
          onAction: () =>
              Navigator.of(context).pop(widget.filters.copyWith(worker: null)),
        ),
        _OptionRow(
          label: 'Anyone',
          selected: _worker == null,
          onTap: () => setState(() => _worker = null),
        ),
        for (final w in widget.workers)
          _OptionRow(
            label: widget.names[w] ?? w,
            selected: _worker == w,
            onTap: () => setState(() => _worker = w),
          ),
        const SizedBox(height: AppTheme.spaceLg),
        ReportButton(
          onPressed: () => Navigator.of(context).pop(_draft),
          label: 'Show ${_countText(widget.countFor(_draft))}',
        ),
      ],
    );
  }
}
