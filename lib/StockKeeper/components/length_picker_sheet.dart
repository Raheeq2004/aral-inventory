import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// "Which length?" — shown when one item code has several rows in `items`
/// (e.g. 1BMBM010-AR801 at 5 m, 6 m and 7 m). The QR only holds the code,
/// so the keeper tells us the length of the bar in their hands.
///
/// Returns the chosen [ItemRow], or null if the sheet was closed.
///
/// Usage:  final row = await showLengthPicker(context, code, rows);
Future<ItemRow?> showLengthPicker(
  BuildContext context,
  String code,
  List<ItemRow> rows,
) {
  // showModalBottomSheet returns a Future that completes with the value
  // given to Navigator.pop(context, value) inside the sheet.
  return showModalBottomSheet<ItemRow>(
    context: context,
    showDragHandle: true, // the small grey bar on top
    isScrollControlled: true, // lets the sheet grow for many lengths
    builder: (context) => _LengthPicker(code: code, rows: rows),
  );
}

class _LengthPicker extends StatelessWidget {
  const _LengthPicker({required this.code, required this.rows});

  final String code;
  final List<ItemRow> rows;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    // How many rows share each length? 2+ = a DUPLICATE in the database
    // (same code AND same length). We still show both, with a warning,
    // so the keeper chooses knowingly instead of the app picking silently.
    final countByLength = <double, int>{};
    for (final r in rows) {
      // update(key, change, ifAbsent): +1 if the length is already there,
      // otherwise start at 1.
      countByLength.update(r.length, (n) => n + 1, ifAbsent: () => 1);
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.spaceXl,
          0,
          AppTheme.spaceXl,
          AppTheme.spaceLg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min, // only as tall as its content
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Which length?', style: text.titleLarge),
            const SizedBox(height: AppTheme.spaceXs),
            // one short line: which item, and what to do
            Text('$code · choose the bar you hold', style: text.bodyMedium),
            const SizedBox(height: AppTheme.spaceMd),
            // Flexible + ListView: the list scrolls if there are many lengths
            // (one code has 9!) instead of overflowing the screen.
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: rows.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppTheme.spaceSm),
                itemBuilder: (context, i) {
                  final r = rows[i];
                  final duplicate = (countByLength[r.length] ?? 0) > 1;
                  return _LengthTile(
                    length: lengthText(r.length),
                    stock: r.quantity,
                    duplicate: duplicate,
                    // Navigator.pop with a value → it becomes the result
                    // of showLengthPicker(...)
                    onTap: () => Navigator.pop(context, r),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LengthTile extends StatelessWidget {
  const _LengthTile({
    required this.length,
    required this.stock,
    required this.duplicate,
    required this.onTap,
  });

  final String length;
  final int stock;
  final bool duplicate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final shape = RoundedRectangleBorder(
      borderRadius: AppTheme.borderRadiusMd,
      // a duplicate gets a yellow outline ("be careful"); the rest are plain
      side: BorderSide(
        color: duplicate ? AppTheme.warningBorder : AppTheme.borderColor,
        width: duplicate ? AppTheme.borderMedium : AppTheme.borderThin,
      ),
    );

    return Material(
      color: AppTheme.surfaceColor,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceMd),
          child: Row(
            children: [
              const Icon(Icons.straighten, color: AppTheme.textColorSecondary),
              const SizedBox(width: AppTheme.spaceMd),
              Text(length, style: text.titleMedium),
              if (duplicate) ...[
                const SizedBox(width: AppTheme.spaceSm),
                // Outline chip: icon + word, dark text (colour is only on
                // the outline and the icon, like every other chip).
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spaceSm,
                    vertical: AppTheme.spaceXs / 2,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: AppTheme.borderRadiusFull,
                    border: Border.all(
                      color: AppTheme.warningBorder,
                      width: AppTheme.borderMedium,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: AppTheme.iconSm - 2,
                        color: AppTheme.warningColor,
                      ),
                      const SizedBox(width: AppTheme.spaceXs),
                      Text(
                        'Duplicate',
                        style: text.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textColorPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const Spacer(), // pushes the stock to the right
              Text('$stock pcs', style: text.bodyMedium),
              const SizedBox(width: AppTheme.spaceXs),
              const Icon(
                Icons.chevron_right,
                color: AppTheme.textColorSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
