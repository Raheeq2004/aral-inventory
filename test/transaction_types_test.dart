import 'package:aral_project/Admin/Models/transaction_types.dart';
import 'package:flutter_test/flutter_test.dart';

// Checks that a type is SAVED as «Arabic · SHORT» and that every older way
// of writing it (only the Arabic name, or a code) is still understood.
void main() {
  test('display = Arabic name, a dot, the English shortcut', () {
    expect(typeByCode('services_in')!.display, 'خدمات · SRV');
    expect(typeByCode('sales_delivery')!.display, 'مبيعات · DOP');
  });

  test('the reversal has no shortcut: only the Arabic name', () {
    expect(kReversalType.display, 'عكس عملية');
  });

  test('the saved text is understood', () {
    expect(normalizeType('خدمات · SRV', 'IN'), 'services_in');
    expect(normalizeType('تالف · scrap', 'OUT'), 'damaged');
    expect(normalizeType('عكس عملية', 'IN'), 'reversal');
  });

  test('older rows (Arabic name only, or a code) still work', () {
    expect(normalizeType('خدمات', 'IN'), 'services_in');
    expect(normalizeType('issue_out', 'OUT'), 'issue_out');
  });

  test('the two adjustments are told apart by the direction', () {
    expect(normalizeType('تسوية جرد · Adj', 'IN'), 'adjustment_in');
    expect(normalizeType('تسوية جرد · Adj', 'OUT'), 'adjustment_out');
  });

  test('typeDisplay shows the same text for every way of writing it', () {
    expect(typeDisplay('خدمات', 'IN'), 'خدمات · SRV');
    expect(typeDisplay('services_in', 'IN'), 'خدمات · SRV');
    expect(typeDisplay('خدمات · SRV', 'IN'), 'خدمات · SRV');
  });
}