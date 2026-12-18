import 'package:aral_project/Admin/ImportPage/excel_sheet_reader.dart';
import 'package:aral_project/Admin/ImportPage/import_checker.dart'
    show ImportRowStatus;
import 'package:aral_project/Admin/ImportPage/label_item.dart';
import 'package:aral_project/Admin/ImportPage/location_import_checker.dart';
import 'package:flutter_test/flutter_test.dart';

// The checker is "pure" (no Firebase, no screen), so it is tested with
// plain lists, exactly like the sheets the Excel reader gives it.

/// A sheet like the manager's: Warehouse | Rack | Shelf No | Location Code.
SheetRows _sheet(String name, List<List<Object?>> rows) => (
  name: name,
  rows: [
    ['Warehouse', 'Rack', 'Shelf No', 'Location Code'],
    ...rows,
  ],
);

void main() {
  test('every sheet is read and the code is built from 3 columns', () {
    final result = LocationImportChecker.check(
      [
        _sheet('WH1 Locations', [
          ['WH1', 'A1', '01', '=CONCATENATE(A2,"-",B2,"-",C2)'],
          ['WH1', 'A1', '02', '=CONCATENATE(A3,"-",B3,"-",C3)'],
        ]),
        _sheet('WH2 Locations', [
          ['WH2', 'B3', '10', null],
        ]),
      ],
      {},
    );

    expect(result.fileProblem, isNull);
    expect(result.newCount, 3);
    expect([for (final r in result.newRows) r.code], [
      'WH1-A1-01',
      'WH1-A1-02',
      'WH2-B3-10',
    ]);
    expect(result.newByWarehouse, {'WH1': 2, 'WH2': 1});
  });

  test('a number shelf becomes 2 digits and text is made CAPITAL', () {
    final result = LocationImportChecker.check([
      _sheet('S', [
        [' wh1 ', 'a1', 7.0, null],
      ]),
    ], {});

    expect(result.newRows.single.code, 'WH1-A1-07');
  });

  test('shelves already in Firebase, or repeated in the file, are Exists', () {
    final result = LocationImportChecker.check(
      [
        _sheet('S', [
          ['WH1', 'A1', '01', null], // already in Firebase
          ['WH1', 'A1', '02', null], // new
          ['WH1', 'A1', '02', null], // repeated in the file
        ]),
      ],
      {'WH1-A1-01'},
    );

    expect(result.newCount, 1);
    expect(result.existsCount, 2);
    expect(result.rows[0].status, ImportRowStatus.exists);
    expect(result.rows[2].message, contains('Repeated'));
  });

  test('a shape the scanner would refuse is an error, with the row', () {
    final result = LocationImportChecker.check([
      _sheet('WH1 Locations', [
        ['WH1', 'A1', '1A', null], // not 2 digits
        ['STORE', 'A1', '01', null], // not WH + number
        ['WH1', '', '01', null], // no rack
        [null, null, null, null], // empty line: ignored
      ]),
    ], {});

    expect(result.errorCount, 3);
    expect(result.rows.length, 3); // the empty line is not a row
    expect(result.rows.first.sheetName, 'WH1 Locations');
    expect(result.rows.first.rowNumber, 2);
    expect(result.canImport, isFalse);
  });

  test('a missing column is a problem with the whole file', () {
    final result = LocationImportChecker.check([
      (
        name: 'S',
        rows: [
          ['Warehouse', 'Rack'],
          ['WH1', 'A1'],
        ],
      ),
    ], {});

    expect(result.fileProblem, contains('Shelf No'));
  });

  test('a shelf sticker: the QR is the code, the caption is readable', () {
    const label = ShelfLabel('WH1-A1-01');
    expect(label.qrText, 'WH1-A1-01');
    expect(label.caption, 'WH1 · A1 · 01');
  });
}