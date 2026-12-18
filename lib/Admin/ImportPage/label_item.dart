import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:aral_project/StockKeeper/models/scan_labels.dart';

// What ANY sticker needs to be drawn: the text inside the QR, and one small
// line under it. The PDF builder and the preview only know this interface,
// so the same code prints item stickers AND shelf stickers.
//   `abstract interface class` = a list of getters a class promises to have.
abstract interface class QrLabel {
  /// The text INSIDE the QR (it is also printed in bold under the QR).
  String get qrText;

  /// The small second line under the QR.
  String get caption;
}

// One ITEM sticker: everything the label needs, nothing else.
// Both flows make these: new items (after saving) and reprint (from Firebase).
class LabelItem implements QrLabel {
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
  @override
  String get qrText => productLabel(id);

  /// The second line of an item sticker: the item code, "2MFMF-BT128".
  @override
  String get caption => code;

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

// One SHELF sticker. The QR holds the location code itself ("WH1-A1-01"):
// that is exactly what the stock keeper's scanner reads and looks up in the
// `locations` table.
class ShelfLabel implements QrLabel {
  const ShelfLabel(this.code);

  final String code; // "WH1-A1-01"

  @override
  String get qrText => code;

  /// "WH1 · A1 · 01" = warehouse · rack · shelf, easy to read on the shelf.
  /// A code with another shape gets no second line.
  @override
  String get caption {
    final parts = code.split('-');
    return parts.length == 3 ? parts.join(' · ') : '';
  }
}