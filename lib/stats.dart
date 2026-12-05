/// Totales guardados en el documento del grupo para no tener que leer todos
/// los gastos cada vez (ahorra lecturas del plan gratis de Firebase).
///
/// En el grupo se guardan:
///   balances: {uid: saldo}                     (positivo = le deben)
///   stats: {m202612: {t: {cat: total},          (total del grupo por categoría)
///                     u: {uid: {cat: parte}},    (parte de cada persona)
///                     i: {cat: ingreso}}}        (ingresos, solo personales)
library;

const statsVersion = 2; // 2: agrega catMemory (sugerencias)

String monthKey(DateTime d) =>
    'm${d.year}${d.month.toString().padLeft(2, '0')}';

DateTime monthFromKey(String k) =>
    DateTime(int.parse(k.substring(1, 5)), int.parse(k.substring(5, 7)));

DateTime _date(Object? v) {
  if (v is DateTime) return v;
  try {
    return (v as dynamic).toDate() as DateTime; // Timestamp
  } catch (_) {
    return DateTime.now();
  }
}

/// Incrementos (ruta de campo -> valor) que produce un gasto/pago/ingreso.
Map<String, int> effectOf(Map<String, dynamic>? e) {
  final out = <String, int>{};
  if (e == null) return out;
  void add(String k, int v) {
    if (v != 0) out[k] = (out[k] ?? 0) + v;
  }

  final type = e['type'] as String? ?? 'expense';
  final amount = (e['amount'] as num?)?.toInt() ?? 0;
  final paidBy = e['paidBy'] as String? ?? '';
  final splits = Map<String, dynamic>.from(e['splits'] as Map? ?? const {});
  final cat = e['category'] as String? ?? 'otros';
  final mk = monthKey(_date(e['date']));

  if (type == 'income') {
    add('stats.$mk.i.$cat', amount);
    return out;
  }
  add('balances.$paidBy', amount);
  splits.forEach((u, v) => add('balances.$u', -(v as num).toInt()));
  if (type == 'expense') {
    add('stats.$mk.t.$cat', amount);
    splits.forEach((u, v) => add('stats.$mk.u.$u.$cat', (v as num).toInt()));
  }
  return out;
}

/// Diferencia entre el efecto nuevo y el anterior (para ediciones).
Map<String, int> diffEffects(Map<String, int> now, Map<String, int> before) {
  final out = <String, int>{};
  for (final k in {...now.keys, ...before.keys}) {
    final v = (now[k] ?? 0) - (before[k] ?? 0);
    if (v != 0) out[k] = v;
  }
  return out;
}

Map<String, int> sumEffects(Iterable<Map<String, int>> list) {
  final out = <String, int>{};
  for (final m in list) {
    m.forEach((k, v) => out[k] = (out[k] ?? 0) + v);
  }
  out.removeWhere((_, v) => v == 0);
  return out;
}

/// Construye los mapas completos (para recalcular desde cero).
({Map<String, dynamic> balances, Map<String, dynamic> stats}) buildAll(
    Iterable<Map<String, dynamic>> expenses) {
  final balances = <String, dynamic>{};
  final stats = <String, dynamic>{};
  final eff = sumEffects(expenses.map(effectOf));
  eff.forEach((path, v) {
    final parts = path.split('.');
    Map<String, dynamic> node = parts.first == 'balances' ? balances : stats;
    for (var i = 1; i < parts.length - 1; i++) {
      node = node.putIfAbsent(parts[i], () => <String, dynamic>{})
          as Map<String, dynamic>;
    }
    node[parts.last] = v;
  });
  return (balances: balances, stats: stats);
}

/// Lectura cómoda de los totales guardados.
class GroupStats {
  final Map<String, dynamic> raw;
  const GroupStats(this.raw);

  Iterable<String> get months => raw.keys;

  Map<String, int> _ints(Object? m) => Map<String, dynamic>.from(m as Map? ?? const {})
      .map((k, v) => MapEntry(k, (v as num).toInt()));

  Map<String, dynamic> _month(String mk) =>
      Map<String, dynamic>.from(raw[mk] as Map? ?? const {});

  /// Gastos por categoría del mes: total del grupo, o la parte de [uid].
  Map<String, int> byCategory(String mk, {String? uid}) {
    final m = _month(mk);
    if (uid == null) return _ints(m['t']);
    return _ints((m['u'] as Map?)?[uid]);
  }

  Map<String, int> income(String mk) => _ints(_month(mk)['i']);

  int total(String mk, {String? uid}) =>
      byCategory(mk, uid: uid).values.fold(0, (a, b) => a + b);
}
