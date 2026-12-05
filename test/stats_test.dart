import 'package:app/logic.dart';
import 'package:app/stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final d = DateTime(2026, 12, 3);
  final a = {
    'type': 'expense', 'amount': 1000, 'paidBy': 'j',
    'splits': {'j': 500, 'a': 500}, 'category': 'luz', 'date': d,
  };
  final p = {
    'type': 'payment', 'amount': 500, 'paidBy': 'a',
    'splits': {'j': 500}, 'category': 'pago', 'date': d,
  };
  final inc = {
    'type': 'income', 'amount': 9000, 'paidBy': 'j',
    'splits': <String, int>{}, 'category': 'sueldo', 'date': d,
  };

  test('efecto de gasto, pago e ingreso', () {
    final e = effectOf(a);
    expect(e['balances.j'], 500);
    expect(e['balances.a'], -500);
    expect(e['stats.m202612.t.luz'], 1000);
    expect(e['stats.m202612.u.a.luz'], 500);
    final all = sumEffects([effectOf(a), effectOf(p), effectOf(inc)]);
    expect(all.containsKey('balances.j'), isFalse); // saldado
    expect(all['stats.m202612.i.sueldo'], 9000);
  });

  test('editar = diferencia', () {
    final b = {...a, 'amount': 2000, 'splits': {'j': 1000, 'a': 1000}, 'category': 'agua'};
    final diff = diffEffects(effectOf(b), effectOf(a));
    expect(diff['stats.m202612.t.luz'], -1000);
    expect(diff['stats.m202612.t.agua'], 2000);
    expect(diff['balances.a'], -500);
  });

  test('recalcular coincide con saldos', () {
    final r = buildAll([a, p]);
    expect(r.balances.isEmpty, isTrue);
    final s = GroupStats(r.stats);
    expect(s.total('m202612'), 1000);
    expect(s.total('m202612', uid: 'j'), 500);
    final r2 = buildAll([a]);
    expect(r2.balances, netBalances([a]));
  });
}
