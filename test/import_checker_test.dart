import 'package:aral_project/Admin/ImportPage/import_checker.dart';
import 'package:aral_project/Admin/Models/item_row.dart';
import 'package:flutter_test/flutter_test.dart';

// A fake "already in the database" item.
ItemRow _existing(String code, double length) => ItemRow(
  key: '0',
  data: {'id': 1, 'Item Code': code, 'Length': length},
);

const _header = ['Item Code', 'Length', 'COLOR', 'UOM Code', 'SW', 'Stock'];

void main() {
  test('a new row is New, code in capitals', () {
    final r = ImportChecker.check(<List<Object?>>[
      _header,
      ['2mfmf-bt140', 6, 'MF', 'PCS', 1.2, 10],
    ], []);
    expect(r.newCount, 1);
    expect(r.rows.first.code, '2MFMF-BT140');
    expect(r.rows.first.stock, 10);
  });

  test('same code + same length already in the system = Exists', () {
    final r = ImportChecker.check(<List<Object?>>[
      _header,
      ['2MFMF-BT128', 6.0],
    ], [_existing('2MFMF-BT128', 6)]);
    expect(r.existsCount, 1);
    expect(r.newCount, 0);
  });

  test('same code with a NEW length = New', () {
    final r = ImportChecker.check(<List<Object?>>[
      _header,
      ['2MFMF-BT128', 4.5],
    ], [_existing('2MFMF-BT128', 6)]);
    expect(r.newCount, 1);
  });

  test('missing length = Error', () {
    final r = ImportChecker.check(<List<Object?>>[
      _header,
      ['3RAL-SL220', null],
    ], []);
    expect(r.errorCount, 1);
    expect(r.rows.first.message, contains('No length'));
    expect(r.rows.first.rowNumber, 2);
  });

  test('a repeated row inside the file: first New, second Exists', () {
    final r = ImportChecker.check(<List<Object?>>[
      _header,
      ['4WHT-AN300', 3],
      ['4WHT-AN300', 3],
    ], []);
    expect(r.newCount, 1);
    expect(r.existsCount, 1);
  });

  test('a missing required column rejects the whole file', () {
    final r = ImportChecker.check(<List<Object?>>[
      ['Item Code', 'COLOR'],
      ['2MFMF-BT140', 'MF'],
    ], []);
    expect(r.fileProblem, isNotNull);
    expect(r.canImport, false);
  });

  test('lengths written as "6 m" and "6,5" are understood', () {
    final r = ImportChecker.check(<List<Object?>>[
      _header,
      ['A1', '6 m'],
      ['A2', '6,5'],
    ], []);
    expect(r.rows[0].length, 6);
    expect(r.rows[1].length, 6.5);
  });

  test('keyOf: same item whatever the case or tiny length difference', () {
    // The Import page uses this key to find the DATABASE item behind a row
    // marked Exists (its id is needed for the QR label).
    expect(
      ImportChecker.keyOf('2mfmf-bt128', 6),
      ImportChecker.keyOf('2MFMF-BT128 ', 6.0000001),
    );
    expect(
      ImportChecker.keyOf('2MFMF-BT128', 6) ==
          ImportChecker.keyOf('2MFMF-BT128', 4.5),
      false,
    );
  });
}