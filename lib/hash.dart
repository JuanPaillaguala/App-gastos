import 'dart:convert';

/// FNV-1a de 64 bits, igual en el teléfono y en la web (en la web los
/// números no tienen 64 bits, así que se calcula en 4 partes de 16 bits).
/// Da exactamente el mismo texto que la versión anterior, para que las
/// filas ya importadas se sigan reconociendo como duplicadas.
String fnv1a64(String s) {
  // h = 0xcbf29ce484222325, parte baja primero.
  final h = [0x2325, 0x8422, 0x9ce4, 0xcbf2];
  const p = [0x01b3, 0x0000, 0x0100, 0x0000]; // 0x100000001b3
  for (final c in utf8.encode(s)) {
    h[0] ^= c;
    final r = [0, 0, 0, 0];
    for (var i = 0; i < 4; i++) {
      for (var j = 0; i + j < 4; j++) {
        r[i + j] += h[i] * p[j];
      }
    }
    var carry = 0;
    for (var k = 0; k < 4; k++) {
      final v = r[k] + carry;
      h[k] = v % 0x10000;
      carry = v ~/ 0x10000;
    }
  }
  // La versión original mostraba el número con signo (64 bits con signo),
  // así que se hace igual: si el bit alto está prendido, "-" y el negativo.
  var neg = false;
  if (h[3] >= 0x8000) {
    neg = true;
    var carry = 1;
    for (var k = 0; k < 4; k++) {
      final v = (0xffff - h[k]) + carry;
      h[k] = v % 0x10000;
      carry = v ~/ 0x10000;
    }
  }
  final hex = h.reversed.map((x) => x.toRadixString(16).padLeft(4, '0')).join();
  final t = hex.replaceFirst(RegExp(r'^0+'), '');
  return '${neg ? '-' : ''}${t.isEmpty ? '0' : t}';
}
