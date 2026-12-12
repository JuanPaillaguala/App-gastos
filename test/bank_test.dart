import 'package:app/bank.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lee la lista de avisos pendientes guardada en el teléfono', () {
    const raw = '[{"id":"1-4180","amount":4180,"merchant":"TUU VERDULERIA","card":"3459",'
        '"postedAt":1765400000000,"title":"t","text":"x","status":"pending"},'
        '{"id":"2-990","amount":990,"merchant":"COPEC","card":"","postedAt":1765500000000}]';
    final items = Bank.parseItems(raw);
    expect(items.length, 2);
    expect(items.first.merchant, 'COPEC'); // el más reciente primero
    expect(items.first.note, 'Aviso CMR');
    expect(items.last.amount, 4180);
    expect(items.last.note, 'Aviso CMR terminada en 3459');
  });
}
