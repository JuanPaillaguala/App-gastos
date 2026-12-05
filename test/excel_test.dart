import 'package:app/categories.dart';
import 'package:app/excel_format.dart';
import 'package:excel/excel.dart' as xl;
import 'package:flutter_test/flutter_test.dart';

final shared = SheetSpec('Casa', false,
    const [Person('j', 'Juan', 'juan@x.com'), Person('a', 'Andrea', 'andrea@x.com')],
    categories, 'j');
final personal = SheetSpec('Mis finanzas', true,
    const [Person('j', 'Juan', 'juan@x.com')], [...categories, ...incomeCategories], 'j');

List<int> book(List<List<Object?>> rows) {
  final b = xl.Excel.createExcel();
  b.rename(b.getDefaultSheet()!, 'Gastos');
  for (final r in rows) {
    b['Gastos'].appendRow([
      for (final v in r)
        v == null
            ? null
            : v is int
                ? xl.IntCellValue(v)
                : v is double
                    ? xl.DoubleCellValue(v)
                    : xl.TextCellValue('$v')
    ]);
  }
  return b.encode()!;
}

void main() {
  test('la plantilla se puede leer de vuelta', () {
    final rows = parseWorkbook(buildTemplate(shared), shared);
    expect(rows.every((r) => r.ok), isTrue, reason: rows.map((r) => r.error).join(';'));
    expect(rows[0].splits, {'j': 15000, 'a': 15000});
    expect(rows[1].paidBy, 'a');
    expect(rows[1].splits, {'j': 150000, 'a': 350000});
    expect(rows[1].category, 'arriendo');
    expect(rows[2].splits, {'j': 20000});
    expect(rows[3].type, 'payment');
    expect(rows[3].splits, {'j': 15000});
    final p = parseWorkbook(buildTemplate(personal), personal);
    expect(p.every((r) => r.ok), isTrue);
    expect(p[0].type, 'income');
    expect(p[2].category, 'streaming');
  });

  test('errores y formatos de texto', () {
    final rows = parseWorkbook(
        book([
          shared.headers,
          ['05-12-2026', 'Pan', 'alimentos', '\$12.500', '', 'andrea', null, null],
          ['xx', 'Malo', '', 100, '', '', null, null],
          ['2026-12-01', 'Raro', 'Supermercado', 1000, '', 'Pedro', null, null],
          ['2026-12-01', 'Mal %', '', 1000, '', '', '40%', '40%'],
          ['2026-12-01', 'Fracción', 'Belleza', 1000, '', '', 0.25, 0.75],
        ]),
        shared);
    expect(rows[0].ok, isTrue);
    expect(rows[0].amount, 12500);
    expect(rows[0].paidBy, 'a');
    expect(rows[0].category, 'otros');
    expect(rows[0].warning, isNotNull);
    expect(rows[1].ok, isFalse);
    expect(rows[2].ok, isFalse);
    expect(rows[3].ok, isFalse);
    expect(rows[4].splits, {'j': 250, 'a': 750});
    expect(rows[4].category, 'belleza');
  });

  test('exportar y volver a leer da lo mismo', () {
    final data = [
      {
        'date': DateTime(2026, 11, 3),
        'description': 'Luz',
        'category': 'luz',
        'amount': 40000,
        'type': 'expense',
        'paidBy': 'a',
        'splits': {'j': 20000, 'a': 20000},
      },
    ];
    final rows = parseWorkbook(buildExport([(shared, data)]), shared);
    expect(rows.single.ok, isTrue);
    expect(rows.single.splits, {'j': 20000, 'a': 20000});
    expect(rows.single.date, DateTime(2026, 11, 3));
    expect(rows.single.category, 'luz');
  });
}
