import 'package:app/categories.dart';
import 'package:app/suggest.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ids = allExpenseCategories(const []).map((c) => c.id).toSet();
  String? s(String d, [Map<String, String> m = const {}]) =>
      suggestCategory(d, m, valid: ids.contains);

  test('diccionario base', () {
    expect(s('Enel noviembre'), 'luz');
    expect(s('Compra Jumbo'), 'supermercado');
    expect(s('uber al aeropuerto'), 'taxi');
    expect(s('Uber Eats sushi'), 'delivery');
    expect(s('Farmacias Cruz Verde'), 'farmacia');
    expect(s('Netflix'), 'streaming');
    expect(s('Pan'), 'panaderia');
    expect(s('pantalón'), 'ropa');
    expect(s('Gastos comunes dic'), 'gastos_comunes');
    expect(s('Pan y queso'), 'panaderia');
    expect(s('Peaje salida puerto'), 'estacionamiento');
    expect(s('Trenza'), isNull);
    expect(s('Unas arepitas'), isNull);
    expect(s('Pasaje tren'), 'pasajes');
    expect(s('xyz'), isNull);
    expect(s(''), isNull);
  });

  test('la memoria gana y aprende correcciones', () {
    expect(s('Jumbo', {'jumbo': 'hogar'}), 'hogar');
    expect(s('JUMBÓ!!', {'jumbo': 'hogar'}), 'hogar');
    // palabra usada 2 veces con la misma categoría
    final m = {'donde la tia': 'comida', 'tia almuerzo': 'comida'};
    expect(s('tia', m), 'comida');
  });

  test('buildCatMemory: lo más reciente gana, sin pagos ni otros', () {
    final mem = buildCatMemory([
      {'description': 'Jumbo', 'category': 'supermercado', 'date': DateTime(2025, 1)},
      {'description': 'jumbo', 'category': 'hogar', 'date': DateTime(2025, 2)},
      {'description': 'Pago', 'category': 'pago', 'type': 'payment', 'date': DateTime(2025, 3)},
      {'description': 'cosa', 'category': 'otros', 'date': DateTime(2025, 3)},
    ]);
    expect(mem, {'jumbo': 'hogar'});
  });

  test('ingresos', () {
    final inc = incomeCategories.map((c) => c.id).toSet();
    expect(suggestCategory('Sueldo diciembre', {}, valid: inc.contains, income: true), 'sueldo');
  });
}
