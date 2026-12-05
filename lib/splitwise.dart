/// Lectura del CSV que exporta Splitwise ("Exportar como hoja de cálculo").
///
/// Formato: Fecha, Descripción, Categoría, Costo, Moneda, y luego una columna
/// por persona con su efecto neto en ese gasto (lo que pagó menos lo que le
/// correspondía). La última fila es el "Total balance" y se ignora.
library;

import 'dart:convert';

/// Parser CSV simple que respeta comillas.
List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  row.add(cell.toString());
  if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
  return rows;
}

/// Convierte "12000.00", "-3.500,50" o "12000" a pesos enteros.
int? parseAmount(String s) => parseCents(s) == null ? null : (parseCents(s)! / 100).round();

/// Igual que [parseAmount] pero en centavos (sin perder decimales).
int? parseCents(String s) {
  var t = s.trim().replaceAll(RegExp(r'[^0-9,.\-]'), '');
  if (t.isEmpty) return null;
  final lastDot = t.lastIndexOf('.');
  final lastComma = t.lastIndexOf(',');
  if (lastComma > lastDot) {
    // Coma decimal (formato es): quitar puntos de miles.
    t = t.replaceAll('.', '').replaceAll(',', '.');
  } else {
    t = t.replaceAll(',', '');
  }
  final v = double.tryParse(t);
  return v == null ? null : (v * 100).round();
}

class SwRow {
  final DateTime date;
  final String description;
  final String category; // categoría de Splitwise, tal cual
  final int cost;
  final String currency;
  final Map<String, int> nets; // persona del CSV -> efecto neto
  final String key; // identificador estable para no importar dos veces
  bool get isPayment {
    final c = category.toLowerCase();
    return c == 'payment' || c == 'pago';
  }

  SwRow(this.date, this.description, this.category, this.cost, this.currency,
      this.nets, this.key);
}

class SwFile {
  final List<String> people;
  final List<SwRow> rows;
  final int skipped;
  SwFile(this.people, this.rows, this.skipped);
}

SwFile parseSplitwise(String text) {
  if (text.startsWith('﻿')) text = text.substring(1);
  final all = parseCsv(text);
  if (all.isEmpty || all.first.length < 6) {
    throw const FormatException(
        'No parece un archivo de Splitwise (faltan columnas).');
  }
  final header = all.first.map((h) => h.trim()).toList();
  final people = header.sublist(5);
  final rows = <SwRow>[];
  var skipped = 0;
  final seen = <String, int>{};
  final cum = <String, int>{};
  for (final r in all.skip(1)) {
    final date = DateTime.tryParse(r.isNotEmpty ? r[0].trim() : '');
    final cost = r.length > 3 ? parseAmount(r[3]) : null;
    if (date == null || cost == null) {
      skipped++; // fila de total o vacía
      continue;
    }
    // Los netos traen centavos (ej: 1287.50). Se redondean de forma
    // acumulada por persona para que el saldo total quede exacto.
    final nets = <String, int>{};
    for (var i = 0; i < people.length; i++) {
      final c = 5 + i < r.length ? parseCents(r[5 + i]) ?? 0 : 0;
      final p = people[i];
      final before = ((cum[p] ?? 0) / 100).round();
      cum[p] = (cum[p] ?? 0) + c;
      nets[p] = (cum[p]! / 100).round() - before;
    }
    // Filas idénticas (ej: dos cafés iguales el mismo día) se distinguen
    // por el número de aparición.
    final base = _hash(r.take(5 + people.length).join('|'));
    seen[base] = (seen[base] ?? 0) + 1;
    final key = '$base-${seen[base]}';
    rows.add(SwRow(date, r[1].trim(), r[2].trim(), cost.abs(),
        r.length > 4 ? r[4].trim() : '', nets, key));
  }
  return SwFile(people, rows, skipped);
}

String _hash(String s) {
  // FNV-1a de 64 bits (suficiente para detectar duplicados).
  var h = 0xcbf29ce484222325;
  for (final c in utf8.encode(s)) {
    h ^= c;
    h = h * 0x100000001b3; // se desborda a propósito (64 bits)
  }
  return h.toUnsigned(64).toRadixString(16);
}

/// Resultado de convertir una fila a nuestro formato.
class Converted {
  final String paidBy;
  final int amount;
  final Map<String, int> splits;
  final String type; // expense | payment
  Converted(this.paidBy, this.amount, this.splits, this.type);
}

/// Convierte una fila a uno o más gastos/pagos que reproducen exactamente
/// el efecto neto de Splitwise. [map] traduce persona del CSV -> uid.
/// [fallbackPayer] se usa cuando todos los netos son 0 (gasto personal).
List<Converted> convertRow(
    SwRow row, Map<String, String> map, String fallbackPayer) {
  // Sumar netos por uid (dos columnas podrían ir a la misma persona).
  final net = <String, int>{};
  row.nets.forEach((name, v) {
    final uid = map[name];
    if (uid != null) net[uid] = (net[uid] ?? 0) + v;
  });
  final pos = net.entries.where((e) => e.value > 0).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final neg = net.entries.where((e) => e.value < 0).toList();

  if (row.isPayment) {
    // Pago: quien pagó tiene neto positivo; quien recibió, negativo.
    if (pos.isEmpty || neg.isEmpty) return [];
    return [
      for (final p in pos)
        for (final n in neg)
          if (pos.length == 1 || neg.length == 1)
            Converted(
                p.key,
                pos.length == 1 ? -n.value : p.value,
                {n.key: pos.length == 1 ? -n.value : p.value},
                'payment'),
    ];
  }

  if (pos.isEmpty) {
    // Nadie le debe a nadie: gasto personal (o dividido justo a lo pagado).
    return [Converted(fallbackPayer, row.cost, {fallbackPayer: row.cost}, 'expense')];
  }

  if (pos.length == 1) {
    // Caso normal: una persona pagó todo.
    final payer = pos.first.key;
    final splits = <String, int>{};
    for (final n in neg) {
      splits[n.key] = -n.value;
    }
    final payerShare = row.cost - pos.first.value;
    if (payerShare > 0) splits[payer] = payerShare;
    final sum = splits.values.fold(0, (a, b) => a + b);
    // Si el costo no cuadra (redondeos), se ajusta el monto al total repartido.
    return [Converted(payer, sum, splits, 'expense')];
  }

  // Varios pagadores: un registro por pagador, repartiendo su saldo a favor
  // entre los deudores en proporción. Mantiene los saldos exactos.
  final totalNeg = neg.fold<int>(0, (a, b) => a - b.value);
  final out = <Converted>[];
  for (final p in pos) {
    final splits = <String, int>{};
    var assigned = 0;
    for (var i = 0; i < neg.length; i++) {
      final v = i == neg.length - 1
          ? p.value - assigned
          : (p.value * -neg[i].value / totalNeg).round();
      splits[neg[i].key] = v;
      assigned += v;
    }
    out.add(Converted(p.key, p.value, splits, 'expense'));
  }
  return out;
}

/// Traduce la categoría de Splitwise (inglés o español) a las nuestras.
String mapCategory(String sw) {
  final c = sw.toLowerCase();
  bool has(List<String> ws) => ws.any(c.contains);
  if (has(['grocer', 'alimento', 'comestible', 'supermerc', 'víveres', 'viveres'])) {
    return 'supermercado';
  }
  if (has(['dining', 'food', 'liquor', 'restaur', 'comida', 'cenar', 'licor'])) {
    return 'comida';
  }
  if (has(['rent', 'mortgage', 'alquiler', 'hipoteca', 'arriendo',
    'household', 'furniture', 'maintenance', 'cleaning', 'muebles',
    'mantenimiento', 'limpieza', 'hogar', 'home', 'casa'])) {
    return 'casa';
  }
  if (has(['electric', 'heat', 'water', 'internet', 'tv', 'phone', 'utilit',
    'trash', 'utilidades', 'electricidad', 'calefacci', 'agua', 'teléfono', 'telefono',
    'basura', 'servicios'])) {
    return 'cuentas';
  }
  if (has(['gas/fuel', 'fuel', 'parking', 'car', 'taxi', 'bus', 'train',
    'transport', 'bicycle', 'combustible', 'gasolina', 'estacionamiento',
    'coche', 'auto', 'tren', 'transporte', 'bicicleta'])) {
    return 'transporte';
  }
  if (has(['medical', 'médic', 'medic', 'salud', 'health'])) return 'salud';
  if (has(['entertainment', 'movie', 'game', 'music', 'sport', 'entreten',
    'película', 'pelicula', 'juego', 'música', 'deporte'])) {
    return 'entretencion';
  }
  if (has(['hotel', 'plane', 'avión', 'avion', 'viaje', 'travel'])) {
    return 'viajes';
  }
  if (has(['cloth', 'ropa'])) return 'ropa';
  if (has(['pet', 'mascota'])) return 'mascotas';
  if (has(['gift', 'regalo'])) return 'regalos';
  return 'otros';
}
