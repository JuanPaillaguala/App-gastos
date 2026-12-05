import 'package:app/logic.dart';
import 'package:app/splitwise.dart';
import 'package:flutter_test/flutter_test.dart';

const csv = '''Date,Description,Category,Cost,Currency,Juan Paillaguala,Andrea Iturra
2025-01-03,Supermercado Lider,Groceries,30000.00,CLP,15000.00,-15000.00
2025-01-05,"Cena, sushi",Dining out,20000.00,CLP,-20000.00,20000.00
2025-01-07,Bencina,Gas/fuel,10000.00,CLP,0.00,0.00
2025-01-08,Arriendo,Rent,500000.00,CLP,-150000.00,150000.00
2025-01-10,Payment,Payment,5000.00,CLP,5000.00,-5000.00
2025-01-10,Payment,Payment,5000.00,CLP,5000.00,-5000.00

2025-01-31,Total balance, , ,CLP,-145000.00,145000.00
''';

void main() {
  test('lee filas, salta total y distingue filas repetidas', () {
    final f = parseSplitwise(csv);
    expect(f.people, ['Juan Paillaguala', 'Andrea Iturra']);
    expect(f.rows.length, 6);
    expect(f.rows[1].description, 'Cena, sushi');
    expect(f.rows[4].key == f.rows[5].key, isFalse);
  });

  test('convierte y reproduce el saldo de Splitwise', () {
    final f = parseSplitwise(csv);
    final map = {'Juan Paillaguala': 'j', 'Andrea Iturra': 'a'};
    final conv = [for (final r in f.rows) ...convertRow(r, map, 'j')];
    final net = netBalances([
      for (final c in conv)
        {'amount': c.amount, 'paidBy': c.paidBy, 'splits': c.splits}
    ]);
    expect(net['j'], -145000);
    expect(net['a'], 145000);
    // Supermercado 50/50 pagado por Juan
    expect(conv[0].paidBy, 'j');
    expect(conv[0].splits, {'j': 15000, 'a': 15000});
    // Bencina personal
    expect(conv[2].splits, {'j': 10000});
    // Arriendo 30/70 pagado por Andrea
    expect(conv[3].splits, {'j': 150000, 'a': 350000});
    expect(conv[4].type, 'payment');
  });

  test('montos con formato español y categorías', () {
    expect(parseAmount('-3.500,50'), -3501);
    expect(parseAmount('12000.00'), 12000);
    expect(mapCategory('Comestibles'), 'supermercado');
    expect(mapCategory('Electricidad'), 'luz');
    expect(mapCategory('Calefacción'), 'gas');
    expect(mapCategory('Gasolina'), 'bencina');
    expect(mapCategory('Electricity'), 'luz');
    expect(mapCategory('General'), 'otros');
  });
}
