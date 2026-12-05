import 'package:intl/intl.dart';

final _clp = NumberFormat.currency(locale: 'es_CL', symbol: '\$', decimalDigits: 0);
final _num = NumberFormat.decimalPattern('es_CL');

String money(int v) => _clp.format(v);

/// Formatea un número con separador de miles (para campos de texto).
String thousands(int v) => _num.format(v);

/// Convierte "12.500" o "12500" en 12500. Devuelve null si no es válido.
int? parseMoney(String s) {
  final clean = s.replaceAll(RegExp(r'[^0-9]'), '');
  if (clean.isEmpty) return null;
  return int.tryParse(clean);
}

String shortDate(DateTime d) => DateFormat('d MMM yyyy', 'es').format(d);
String monthTitle(DateTime d) {
  final s = DateFormat('MMMM yyyy', 'es').format(d);
  return s[0].toUpperCase() + s.substring(1);
}
