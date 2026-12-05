/// Formato Excel de la app: plantilla, exportación y lectura.
///
/// Hoja "Gastos" con columnas:
///   Fecha | Descripción | Categoría | Monto | Tipo | Pagó | Parte (nombre)...
/// En finanzas personales solo: Fecha | Descripción | Categoría | Monto | Tipo
library;

import 'dart:convert';

import 'package:excel/excel.dart' as xl;

import 'categories.dart';
import 'logic.dart';

class Person {
  final String uid;
  final String name; // nombre para mostrar (primer nombre)
  final String email;
  const Person(this.uid, this.name, this.email);
}

/// Lo que el formato necesita saber del grupo.
class SheetSpec {
  final String groupName;
  final bool personal;
  final List<Person> people;
  final List<Category> cats; // gastos + propias (+ ingresos si es personal)
  final String meUid;
  const SheetSpec(
      this.groupName, this.personal, this.people, this.cats, this.meUid);

  List<String> get headers => [
        'Fecha',
        'Descripción',
        'Categoría',
        'Monto',
        'Tipo',
        if (!personal) 'Pagó',
        if (!personal) for (final p in people) 'Parte ${p.name}',
      ];
}

/// Un movimiento listo para guardar (o una fila con error).
class ParsedRow {
  final int line; // número de fila en Excel
  final DateTime? date;
  final String description;
  final String category;
  final int amount;
  final String type; // expense | income | payment
  final String paidBy;
  final Map<String, int> splits;
  final String splitMode;
  final Map<String, double> percents;
  final String? error;
  final String? warning;
  String key = '';

  ParsedRow({
    required this.line,
    this.date,
    this.description = '',
    this.category = 'otros',
    this.amount = 0,
    this.type = 'expense',
    this.paidBy = '',
    this.splits = const {},
    this.splitMode = 'exact',
    this.percents = const {},
    this.error,
    this.warning,
  });

  ParsedRow.error(this.line, String this.error)
      : date = null,
        description = '',
        category = 'otros',
        amount = 0,
        type = 'expense',
        paidBy = '',
        splits = const {},
        splitMode = 'exact',
        percents = const {},
        warning = null;

  bool get ok => error == null;
}

// ---------- Escritura ----------

xl.CellValue? _cell(Object? v) {
  if (v == null) return null;
  if (v is int) return xl.IntCellValue(v);
  if (v is double) return xl.DoubleCellValue(v);
  if (v is DateTime) {
    return xl.DateCellValue(year: v.year, month: v.month, day: v.day);
  }
  return xl.TextCellValue(v.toString());
}

void _row(xl.Sheet s, List<Object?> values) =>
    s.appendRow(values.map(_cell).toList());

String _sheetName(String name, Set<String> used) {
  var n = name.replaceAll(RegExp(r'[\[\]\*\?/\\:]'), ' ').trim();
  if (n.isEmpty) n = 'Grupo';
  if (n.length > 28) n = n.substring(0, 28);
  var out = n;
  var i = 2;
  while (used.contains(out)) {
    out = '$n $i';
    i++;
  }
  used.add(out);
  return out;
}

/// Plantilla vacía con ejemplos e instrucciones.
List<int> buildTemplate(SheetSpec spec) {
  final book = xl.Excel.createExcel();
  final first = book.getDefaultSheet()!;
  book.rename(first, 'Gastos');
  final s = book['Gastos'];
  _row(s, spec.headers);
  final today = DateTime.now();
  if (spec.personal) {
    _row(s, [today, 'Sueldo', 'Sueldo', 1500000, 'ingreso']);
    _row(s, [today, 'Supermercado', 'Supermercado', 45000, 'gasto']);
    _row(s, [today, 'Netflix', 'Streaming (Netflix, Disney...)', 9990, 'gasto']);
  } else {
    final a = spec.people.first.name;
    final b = spec.people.length > 1 ? spec.people[1].name : a;
    final n = spec.people.length;
    _row(s, [today, 'Supermercado', 'Supermercado', 30000, 'gasto', a,
      for (var i = 0; i < n; i++) null]);
    _row(s, [today, 'Arriendo', 'Arriendo / Dividendo', 500000, 'gasto', b,
      for (var i = 0; i < n; i++) i == 0 ? '30%' : (i == 1 ? '70%' : null)]);
    _row(s, [today, 'Regalo cumpleaños', 'Regalos', 20000, 'gasto', a,
      for (var i = 0; i < n; i++) i == 0 ? 20000 : null]);
    _row(s, [today, 'Pago', '', 15000, 'pago', b,
      for (var i = 0; i < n; i++) i == 0 ? 15000 : null]);
  }
  final ins = book['Instrucciones'];
  for (final line in _instructions(spec)) {
    _row(ins, [line]);
  }
  final cats = book['Categorías'];
  _row(cats, ['Familia', 'Categoría (escribe esta en la hoja Gastos)']);
  for (final c in spec.cats) {
    _row(cats, [familyOf(c, spec.cats).name, c.name]);
  }
  book.setDefaultSheet('Gastos');
  return book.encode()!;
}

List<String> _instructions(SheetSpec spec) => [
      'Cómo llenar la hoja "Gastos" (una fila por movimiento):',
      '',
      'Fecha: formato día-mes-año (ej 05-12-2026) o una fecha de Excel.',
      'Descripción: texto libre.',
      'Categoría: una de la hoja "Categorías". Si no coincide, queda "Otros".',
      'Monto: en pesos, sin decimales (ej 15000).',
      if (spec.personal)
        'Tipo: "gasto" o "ingreso". Vacío = gasto.'
      else
        'Tipo: "gasto" o "pago". Vacío = gasto. Un pago es cuando alguien le devuelve plata a otro.',
      if (!spec.personal) ...[
        'Pagó: nombre de quien pagó (${spec.people.map((p) => p.name).join(', ')}). Vacío = tú.',
        'Columnas "Parte ...": cuánto le corresponde a cada uno.',
        '  - Todas vacías: partes iguales entre todos.',
        '  - Con %: porcentajes (ej 30% y 70%), deben sumar 100%.',
        '  - Con montos: deben sumar el Monto. Ej: solo "Parte ${spec.people.first.name}" = Monto -> es 100% suyo.',
        '  - Gasto personal (no genera deuda): pon el Monto completo en la parte de quien pagó.',
        '  - En un pago, pon el monto en la parte de quien RECIBE.',
      ],
      '',
      'Puedes cargar el mismo archivo dos veces: las filas repetidas se saltan.',
      'Las filas de ejemplo se pueden borrar.',
    ];

/// Exporta movimientos al mismo formato de la plantilla (una hoja por grupo).
/// [data] lista de (spec, movimientos) donde cada movimiento es el mapa
/// guardado en Firestore más 'date' como DateTime.
List<int> buildExport(List<(SheetSpec, List<Map<String, dynamic>>)> data) {
  final book = xl.Excel.createExcel();
  final defaultName = book.getDefaultSheet()!;
  final used = <String>{};
  for (final (spec, rows) in data) {
    final s = book[_sheetName(spec.groupName, used)];
    _row(s, spec.headers);
    for (final r in rows) {
      final type = r['type'] as String? ?? 'expense';
      final splits = Map<String, dynamic>.from(r['splits'] as Map? ?? {});
      final paidBy = r['paidBy'] as String?;
      _row(s, [
        r['date'] as DateTime,
        r['description'] ?? '',
        fullName(categoryById(r['category'] as String?, spec.cats), spec.cats),
        (r['amount'] as num).toInt(),
        type == 'income' ? 'ingreso' : (type == 'payment' ? 'pago' : 'gasto'),
        if (!spec.personal)
          spec.people
              .firstWhere((p) => p.uid == paidBy,
                  orElse: () => Person('', paidBy ?? '', ''))
              .name,
        if (!spec.personal)
          for (final p in spec.people) (splits[p.uid] as num?)?.toInt(),
      ]);
    }
  }
  if (used.isNotEmpty) book.delete(defaultName);
  book.setDefaultSheet(used.isEmpty ? defaultName : used.first);
  return book.encode()!;
}

// ---------- Lectura ----------

String _text(xl.Data? d) {
  final v = d?.value;
  if (v == null) return '';
  return v.toString().trim();
}

DateTime? _date(xl.Data? d) {
  final v = d?.value;
  if (v == null) return null;
  if (v is xl.DateCellValue) return DateTime(v.year, v.month, v.day);
  if (v is xl.DateTimeCellValue) return DateTime(v.year, v.month, v.day);
  if (v is xl.IntCellValue) return _serial(v.value.toDouble());
  if (v is xl.DoubleCellValue) return _serial(v.value);
  final t = v.toString().trim();
  final iso = DateTime.tryParse(t);
  if (iso != null) return DateTime(iso.year, iso.month, iso.day);
  final m = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})').firstMatch(t);
  if (m != null) {
    var y = int.parse(m[3]!);
    if (y < 100) y += 2000;
    final mo = int.parse(m[2]!), da = int.parse(m[1]!);
    if (mo < 1 || mo > 12 || da < 1 || da > 31) return null;
    return DateTime(y, mo, da);
  }
  return null;
}

DateTime? _serial(double v) {
  if (v < 20000 || v > 80000) return null; // fuera de 1954..2119
  final d = DateTime(1899, 12, 30).add(Duration(days: v.floor()));
  return DateTime(d.year, d.month, d.day);
}

/// Número de una celda: int, double, o texto como "15.000", "$15.000".
/// Devuelve (valor, esPorcentaje).
(double?, bool) _number(xl.Data? d) {
  final v = d?.value;
  if (v == null) return (null, false);
  if (v is xl.IntCellValue) return (v.value.toDouble(), false);
  if (v is xl.DoubleCellValue) return (v.value, false);
  final t = v.toString().trim();
  if (t.isEmpty) return (null, false);
  final pct = t.endsWith('%');
  var n = t.replaceAll(RegExp(r'[^0-9,.\-]'), '');
  if (n.isEmpty) return (null, pct);
  if (pct) {
    return (double.tryParse(n.replaceAll(',', '.')), true);
  }
  // Pesos: "." y "," son separadores de miles salvo que haya decimales
  // claros (ej "1500,5" o "1500.50").
  final dec = RegExp(r'^-?\d+[.,]\d{1,2}$');
  if (dec.hasMatch(n)) return (double.tryParse(n.replaceAll(',', '.')), false);
  return (double.tryParse(n.replaceAll(RegExp(r'[.,]'), '')), false);
}

String _norm(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[áà]'), 'a')
    .replaceAll(RegExp('[éè]'), 'e')
    .replaceAll(RegExp('[íì]'), 'i')
    .replaceAll(RegExp('[óò]'), 'o')
    .replaceAll(RegExp('[úùü]'), 'u')
    .trim();

Category? _findCategory(String name, List<Category> cats) {
  // "Servicios de casa › Luz" o "Servicios de casa > Luz": vale la última parte.
  final parts = name.split(RegExp(r'[›>]'));
  final n = _norm(parts.last);
  if (n.isEmpty) return null;
  for (final c in cats) {
    if (_norm(c.name) == n || c.id == n) return c;
  }
  for (final c in cats) {
    final first = _norm(c.name).split(' ').first;
    if ((n.length >= 3 && _norm(c.name).startsWith(n)) ||
        (first.length >= 4 && n.startsWith(first))) {
      return c;
    }
  }
  return null;
}

Person? _findPerson(String name, List<Person> people) {
  final n = _norm(name);
  if (n.isEmpty) return null;
  for (final p in people) {
    if (_norm(p.name) == n || _norm(p.email) == n) return p;
  }
  for (final p in people) {
    final first = _norm(p.name).split(' ').first;
    if (first.isNotEmpty && (n.startsWith(first) || first.startsWith(n))) {
      return p;
    }
    if (p.email.isNotEmpty && _norm(p.email).startsWith(n)) return p;
  }
  return null;
}

/// Lee la primera hoja con encabezado "Fecha" (o la hoja "Gastos").
List<ParsedRow> parseWorkbook(List<int> bytes, SheetSpec spec) {
  final book = xl.Excel.decodeBytes(bytes);
  xl.Sheet? sheet = book.tables['Gastos'];
  if (sheet == null) {
    for (final t in book.tables.values) {
      if (t.rows.isNotEmpty && _norm(_text(t.rows.first.firstOrNull)) == 'fecha') {
        sheet = t;
        break;
      }
    }
  }
  if (sheet == null || sheet.rows.isEmpty) {
    throw const FormatException(
        'No encontré una hoja con la columna "Fecha" en la primera fila.');
  }
  final rows = sheet.rows;
  final header = rows.first.map((d) => _norm(_text(d))).toList();
  int col(String name) => header.indexOf(_norm(name));
  final cFecha = col('Fecha'),
      cDesc = col('Descripción'),
      cCat = col('Categoría'),
      cMonto = col('Monto'),
      cTipo = col('Tipo'),
      cPago = col('Pagó');
  if (cFecha < 0 || cMonto < 0) {
    throw const FormatException('Faltan las columnas "Fecha" o "Monto".');
  }
  // Columnas "Parte X" -> persona.
  final parts = <int, Person>{};
  var order = 0;
  for (var i = 0; i < header.length; i++) {
    if (header[i].startsWith('parte')) {
      final who = header[i].substring(5).trim();
      final p = _findPerson(who, spec.people) ??
          (order < spec.people.length ? spec.people[order] : null);
      if (p != null) parts[i] = p;
      order++;
    }
  }

  xl.Data? at(List<xl.Data?> r, int c) => c >= 0 && c < r.length ? r[c] : null;

  final out = <ParsedRow>[];
  final seen = <String, int>{};
  for (var i = 1; i < rows.length; i++) {
    final r = rows[i];
    final line = i + 1;
    if (r.every((d) => _text(d).isEmpty)) continue;
    final date = _date(at(r, cFecha));
    if (date == null) {
      out.add(ParsedRow.error(line, 'Fecha inválida: "${_text(at(r, cFecha))}"'));
      continue;
    }
    final (amt, _) = _number(at(r, cMonto));
    final amount = amt?.round() ?? 0;
    if (amount <= 0) {
      out.add(ParsedRow.error(line, 'Monto inválido: "${_text(at(r, cMonto))}"'));
      continue;
    }
    final desc = _text(at(r, cDesc));
    final tipo = _norm(_text(at(r, cTipo)));
    final type = tipo.startsWith('ingreso')
        ? 'income'
        : tipo.startsWith('pago')
            ? 'payment'
            : 'expense';
    if (type == 'income' && !spec.personal) {
      out.add(ParsedRow.error(line,
          'Los ingresos solo se pueden cargar en "Mis finanzas".'));
      continue;
    }
    if (type == 'payment' && spec.personal) {
      out.add(ParsedRow.error(line, 'Los pagos no aplican en "Mis finanzas".'));
      continue;
    }
    String? warning;
    final catText = _text(at(r, cCat));
    var cat = type == 'payment' ? paymentCategory : _findCategory(catText, spec.cats);
    if (cat == null) {
      cat = type == 'income'
          ? incomeCategories.last
          : categoryById('otros');
      if (catText.isNotEmpty) warning = 'Categoría "$catText" no existe: queda "${cat.name}"';
    }

    var paidBy = spec.meUid;
    var splits = <String, int>{};
    var mode = 'exact';
    var percents = <String, double>{};
    if (spec.personal) {
      splits = type == 'income' ? {} : {spec.meUid: amount};
    } else {
      final payerText = _text(at(r, cPago));
      if (payerText.isNotEmpty) {
        final p = _findPerson(payerText, spec.people);
        if (p == null) {
          out.add(ParsedRow.error(line, 'No sé quién es "$payerText" en la columna Pagó'));
          continue;
        }
        paidBy = p.uid;
      }
      final vals = <String, (double, bool)>{};
      parts.forEach((c, p) {
        final (v, pct) = _number(at(r, c));
        if (v != null && v != 0) vals[p.uid] = (v, pct);
      });
      if (type == 'payment') {
        if (vals.length != 1) {
          out.add(ParsedRow.error(line,
              'En un pago pon el monto solo en la parte de quien recibe'));
          continue;
        }
        final to = vals.keys.first;
        if (to == paidBy) {
          out.add(ParsedRow.error(line, 'Un pago no puede ser a uno mismo'));
          continue;
        }
        splits = {to: amount};
      } else if (vals.isEmpty) {
        mode = 'equal';
        splits = splitEqual(amount, [for (final p in spec.people) p.uid]);
      } else if (vals.values.any((v) => v.$2) ||
          (vals.values.every((v) => v.$1 <= 1) &&
              (vals.values.fold<double>(0, (a, b) => a + b.$1) - 1).abs() < 0.001)) {
        // Porcentajes ("30%") o fracciones de Excel (0,3 con formato %).
        final asPct = {
          for (final e in vals.entries)
            e.key: e.value.$2 ? e.value.$1 : e.value.$1 * 100
        };
        final sum = asPct.values.fold<double>(0, (a, b) => a + b);
        if ((sum - 100).abs() > 0.01) {
          out.add(ParsedRow.error(line, 'Los porcentajes suman ${sum.toStringAsFixed(1)}%, deben sumar 100%'));
          continue;
        }
        mode = 'percent';
        percents = asPct;
        splits = splitPercent(amount, asPct);
      } else {
        splits = {for (final e in vals.entries) e.key: e.value.$1.round()};
        final sum = splits.values.fold(0, (a, b) => a + b);
        if (sum != amount) {
          out.add(ParsedRow.error(line,
              'Las partes suman $sum y el monto es $amount'));
          continue;
        }
      }
    }
    final row = ParsedRow(
      line: line,
      date: date,
      description: desc.isEmpty ? (type == 'payment' ? 'Pago' : cat.name) : desc,
      category: cat.id,
      amount: amount,
      type: type,
      paidBy: paidBy,
      splits: splits,
      splitMode: mode,
      percents: percents,
      warning: warning,
    );
    final base = _hash(
        '${date.toIso8601String()}|${row.description}|$amount|$type|$paidBy|${splits.entries.map((e) => '${e.key}:${e.value}').join(',')}');
    seen[base] = (seen[base] ?? 0) + 1;
    row.key = 'xl-$base-${seen[base]}';
    out.add(row);
  }
  return out;
}

String _hash(String s) {
  var h = 0xcbf29ce484222325;
  for (final c in utf8.encode(s)) {
    h ^= c;
    h = h * 0x100000001b3;
  }
  return h.toUnsigned(64).toRadixString(16);
}
