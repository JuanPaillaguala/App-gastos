/// Lógica pura (sin Firebase) para dividir montos y calcular saldos.
/// Todos los montos son enteros en la unidad mínima de la moneda (CLP: pesos).
library;

/// Reparte [amount] en partes iguales entre [uids]. El resto (pesos que no
/// alcanzan a dividirse) se asigna de a 1 a los primeros de la lista.
Map<String, int> splitEqual(int amount, List<String> uids) {
  if (uids.isEmpty) return {};
  final base = amount ~/ uids.length;
  var rest = amount - base * uids.length;
  final out = <String, int>{};
  for (final u in uids) {
    out[u] = base + (rest > 0 ? 1 : 0);
    if (rest > 0) rest--;
  }
  return out;
}

/// Reparte según porcentajes (deben sumar 100). Ajusta el redondeo en el
/// último participante para que la suma sea exacta.
Map<String, int> splitPercent(int amount, Map<String, double> percents) {
  final entries = percents.entries.where((e) => e.value > 0).toList();
  final out = <String, int>{};
  var assigned = 0;
  for (var i = 0; i < entries.length; i++) {
    final e = entries[i];
    final v = i == entries.length - 1
        ? amount - assigned
        : (amount * e.value / 100).round();
    out[e.key] = v;
    assigned += v;
  }
  return out;
}

/// Saldo neto de cada persona: positivo = le deben, negativo = debe.
/// [expenses] son mapas con `amount`, `paidBy` y `splits`.
Map<String, int> netBalances(Iterable<Map<String, dynamic>> expenses) {
  final net = <String, int>{};
  for (final e in expenses) {
    final amount = (e['amount'] as num).toInt();
    final paidBy = e['paidBy'] as String;
    net[paidBy] = (net[paidBy] ?? 0) + amount;
    final splits = Map<String, dynamic>.from(e['splits'] as Map);
    splits.forEach((uid, v) {
      net[uid] = (net[uid] ?? 0) - (v as num).toInt();
    });
  }
  return net;
}

class Debt {
  final String from;
  final String to;
  final int amount;
  const Debt(this.from, this.to, this.amount);
  @override
  String toString() => '$from->$to:$amount';
}

/// Simplifica los saldos en la menor cantidad práctica de pagos
/// (algoritmo voraz: el que más debe le paga al que más le deben).
List<Debt> simplifyDebts(Map<String, int> net) {
  final debtors = net.entries
      .where((e) => e.value < 0)
      .map((e) => MapEntry(e.key, -e.value))
      .toList();
  final creditors = net.entries.where((e) => e.value > 0).toList();
  debtors.sort((a, b) => b.value.compareTo(a.value));
  creditors.sort((a, b) => b.value.compareTo(a.value));
  final d = debtors.map((e) => [e.key, e.value]).toList();
  final c = creditors.map((e) => [e.key, e.value]).toList();
  final out = <Debt>[];
  var i = 0, j = 0;
  while (i < d.length && j < c.length) {
    final pay = (d[i][1] as int) < (c[j][1] as int)
        ? d[i][1] as int
        : c[j][1] as int;
    if (pay > 0) out.add(Debt(d[i][0] as String, c[j][0] as String, pay));
    d[i][1] = (d[i][1] as int) - pay;
    c[j][1] = (c[j][1] as int) - pay;
    if (d[i][1] == 0) i++;
    if (c[j][1] == 0) j++;
  }
  return out;
}
