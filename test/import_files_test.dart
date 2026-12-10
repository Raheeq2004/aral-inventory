
import 'package:aral_project/Admin/ImportPage/excel_sheet_reader.dart';
import 'package:aral_project/Admin/ImportPage/import_checker.dart';
import 'package:aral_project/Admin/ImportPage/import_files.dart';
import 'package:aral_project/Admin/ImportPage/label_item.dart';
import 'package:aral_project/Admin/ImportPage/label_pdf_builder.dart';
import 'package:flutter_test/flutter_test.dart';

const _items = [
  LabelItem(id: 1201, code: '2MFMF-BT140', length: 6, color: 'MF'),
  LabelItem(id: 1202, code: '3RAL-SL220', length: 4.5, color: 'SL'),
];

void main() {
  test('the label PDF is a real PDF (A4 and thermal)', () async {
    for (final f in [LabelFormat.a4, LabelFormat.thermal]) {
      final bytes = await LabelPdfBuilder.build(_items, f);
      // every PDF file starts with the text "%PDF"
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      expect(bytes.length, greaterThan(1000));
    }
  });

  test('the PDF file name shows the id range', () {
    expect(
      LabelPdfBuilder.fileName(_items, LabelFormat.a4),
      'ARAL_labels_a4_1201-1202.pdf',
    );
  });

  test('the template is accepted by our own reader and checker', () {
    final sheet = ExcelSheetReader.read(ImportFiles.template());
    expect(sheet.first, ImportFiles.templateColumns);
    final result = ImportChecker.check(sheet, []);
    expect(result.fileProblem, isNull); // columns are right (no rows yet)
  });

  test('the codes sheet holds the ITM text', () {
    final sheet = ExcelSheetReader.read(ImportFiles.codesSheet(_items));
    expect(sheet[1], [1201, '2MFMF-BT140', 6, 'MF', 'ITM-1201']);
  });
}