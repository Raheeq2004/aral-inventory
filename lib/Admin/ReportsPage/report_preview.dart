import 'package:aral_project/Admin/ReportsPage/report_filters.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// How many rows the preview table shows.
const int kPreviewRows = 4;

class ReportPreview extends StatelessWidget {
  const ReportPreview({
    super.key,
    required this.fileName,
    required this.totalRows,
    required this.headers,
    required this.rows,
    this.groupLabels = const [],
    this.summary = const [],
    this.columnFlex,
    this.numericColumns = const {},
    this.signedColumn,
    this.emptyTitle = 'No transactions match.',
    this.emptyHint = 'Try a longer period or fewer filters.',
  });

  final List<String> groupLabels;
  final List<String> summary;
  final String fileName;

  /// ALL rows of the file (the table only shows [rows], the first ones).
  final int totalRows;
  final List<String> headers;
  final List<List<String>> rows;

  /// Relative width of each column (same length as [headers]).
  final List<double>? columnFlex;

  /// Columns that hold numbers: aligned to the right.
  final Set<int> numericColumns;

  /// The column that holds signed numbers ("+151" / "−200"): coloured and
  /// aligned to the right. `null` = no coloured column.
  final int? signedColumn;

  final String emptyTitle;
  final String emptyHint;

  /// "+151" -> green, "−200" -> red, anything else -> null (plain).
  /// Both the real minus "−" and the hyphen "-" are understood.
  static Color? _signColor(String value) {
    if (value.startsWith('+')) return AppTheme.successColor;
    if (value.startsWith('−') || value.startsWith('-')) {
      return AppTheme.errorColor;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final more = totalRows - rows.length;

    return Material(
      color: AppTheme.surfaceColor,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: AppTheme.borderRadiusMd,
        side: BorderSide(color: AppTheme.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ---- file name + row count ----
            Row(
              children: [
                const Icon(
                  Icons.description_outlined,
                  size: AppTheme.iconMd,
                  color: AppTheme.primaryColor,
                ),
                const SizedBox(width: AppTheme.spaceSm),
                Expanded(
                  child: Text(
                    fileName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge,
                  ),
                ),
                const SizedBox(width: AppTheme.spaceSm),
                Text(rowsText(totalRows), style: textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: AppTheme.spaceMd),

            if (totalRows > 0)
              for (final line in summary)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    line,
                    style: line == summary.first
                        ? textTheme.titleSmall
                        : textTheme.bodySmall,
                  ),
                ),
            // ---- nothing matches ----
            if (totalRows == 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceLg),
                child: Column(
                  children: [
                    Text(emptyTitle, style: textTheme.titleMedium),
                    const SizedBox(height: AppTheme.spaceXs),
                    Text(
                      emptyHint,
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              )
            else ...[
              // ---- the table ----
              for (var start = 0; start < rows.length; start++)
                if (start == 0 ||
                    (groupLabels.isNotEmpty &&
                        groupLabels[start] != groupLabels[start - 1])) ...[
                  if (groupLabels.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        'Item • ${groupLabels[start]}',
                        style: textTheme.titleSmall,
                      ),
                    ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: headers.length > 7 ? 1000 : 820,
                      child: ClipRRect(
                        borderRadius: AppTheme.borderRadiusSm,
                        child: Table(
                          columnWidths: {
                            for (var i = 0; i < headers.length; i++)
                              i: FlexColumnWidth(columnFlex?[i] ?? 1),
                          },
                          border: TableBorder.all(
                            color: AppTheme.borderColor,
                            borderRadius: AppTheme.borderRadiusSm,
                          ),
                          children: [
                            // header = pale green
                            TableRow(
                              decoration: const BoxDecoration(
                                color: AppTheme.primaryContainer,
                              ),
                              children: [
                                for (var c = 0; c < headers.length; c++)
                                  _cell(
                                    context,
                                    headers[c],
                                    header: true,
                                    alignEnd: _isNumeric(c),
                                  ),
                              ],
                            ),
                            for (final row
                                in rows.skip(start).take(_groupSize(start)))
                              TableRow(
                                decoration:
                                    headers.contains('Type') &&
                                        row[headers.indexOf('Type')] == 'O.B'
                                    ? BoxDecoration(
                                        color: AppTheme.primaryContainer
                                            .withAlpha(128),
                                      )
                                    : null,
                                children: [
                                  for (var c = 0; c < row.length; c++)
                                    _cell(
                                      context,
                                      row[c],
                                      alignEnd: _isNumeric(c),
                                      color: headers[c] == 'Stock'
                                          ? AppTheme.primaryColor
                                          : headers[c] == 'IN' && row[c] != '0'
                                          ? AppTheme.successColor
                                          : headers[c] == 'OUT' && row[c] != '0'
                                          ? AppTheme.errorColor
                                          : c == signedColumn
                                          ? _signColor(row[c])
                                          : null,
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              if (more > 0)
                Padding(
                  padding: const EdgeInsets.only(top: AppTheme.spaceSm),
                  child: Center(
                    child: Text(
                      '+ ${fmtCount(more)} more rows',
                      style: textTheme.bodySmall,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  int _groupSize(int start) {
    if (groupLabels.isEmpty) return rows.length;
    var end = start + 1;
    while (end < rows.length && groupLabels[end] == groupLabels[start]) {
      end++;
    }
    return end - start;
  }

  bool _isNumeric(int column) =>
      column == signedColumn || numericColumns.contains(column);

  Widget _cell(
    BuildContext context,
    String text, {
    bool header = false,
    bool alignEnd = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 3,
        vertical: AppTheme.spaceSm,
      ),
      child: Text(
        text,
        softWrap: true,
        overflow: TextOverflow.ellipsis,
        textAlign: alignEnd ? TextAlign.end : TextAlign.start,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: header || color != null ? FontWeight.w600 : null,
          color: header
              ? AppTheme.onPrimaryContainer
              : (color ?? AppTheme.textColorPrimary),
        ),
      ),
    );
  }
}
