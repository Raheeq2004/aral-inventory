import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';

// One sticker: everything the label needs, nothing else.
// Both flows make these: new items (after saving) and reprint (from Firebase).
class LabelItem {
  const LabelItem({
    required this.id,
    required this.code,
    required this.length,
    this.color = '',
  });

  final int id;
  final String code;
  final double length; // metres
  final String color;

  /// The text INSIDE the QR: "ITM-1201" (same helper the scanner uses).
  String get qrText => productLabel(id);

  /// "6 m · MF" (or just "6 m" when there is no colour). Same text as the
  /// label script prints.
  String get lengthAndColor =>
      color.isEmpty ? lengthText(length) : '${lengthText(length)} · $color';

  /// A label from an existing database row. Returns null when the row has
  /// no id (it can't have a QR).
  static LabelItem? fromRow(ItemRow row) {
    final id = row.id;
    if (id == null) return null;
    return LabelItem(
      id: id,
      code: row.code,
      length: row.length,
      color: row.color,
    );
  }
}
