import 'package:app/logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('división igual reparte el resto', () {
    expect(splitEqual(1001, ['a', 'b']), {'a': 501, 'b': 500});
    expect(splitEqual(100, ['a', 'b', 'c']), {'a': 34, 'b': 33, 'c': 33});
  });

  test('porcentajes suman exacto', () {
    final s = splitPercent(9999, {'a': 70, 'b': 30});
    expect(s['a']! + s['b']!, 9999);
    expect(s['a'], 6999);
  });

  test('saldos y simplificación', () {
    final exps = [
      {'amount': 10000, 'paidBy': 'a', 'splits': {'a': 5000, 'b': 5000}},
      {'amount': 4000, 'paidBy': 'b', 'splits': {'a': 4000}}, // 100% a
      {'amount': 3000, 'paidBy': 'b', 'splits': {'b': 3000}}, // personal
    ];
    final net = netBalances(exps);
    expect(net, {'a': 1000, 'b': -1000});
    expect(simplifyDebts(net).single.toString(), 'b->a:1000');
  });

  test('tres personas', () {
    final d = simplifyDebts({'a': 3000, 'b': -1000, 'c': -2000});
    expect(d.map((e) => e.toString()), ['c->a:2000', 'b->a:1000']);
  });
}
