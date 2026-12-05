import 'dart:convert';
import 'dart:math';

import 'package:app/hash.dart';
import 'package:flutter_test/flutter_test.dart';

// Versión original (solo funciona con enteros de 64 bits).
String old(String s) {
  var h = 0xcbf29ce484222325;
  for (final c in utf8.encode(s)) {
    h ^= c;
    h = h * 0x100000001b3;
  }
  return h.toUnsigned(64).toRadixString(16);
}

// Valores calculados con la versión original (sirve también en la web).
const golden = {
    "": '-340d631b7bdddcdb',
    "a": '-509c23b379fe1374',
    "Jumbo|1234|ñandú": '-1917a1f1415d7de0',
    "2025-01-01|Pan|1500|expense": '48e4b39e548090d',
    "Supermercado Líder 🍞": '-12d265c3b60a761e',
    "xl-test": '-7d17e23ddee090f0',
};

void main() {
  test('fnv1a64 da los valores guardados', () {
    golden.forEach((s, h) => expect(fnv1a64(s), h, reason: s));
  });

  test('fnv1a64 igual a la versión original', () {
    final rnd = Random(1);
    final samples = ['', 'a', 'Jumbo|1234|ñandú', '2025-01-01|Pan|1500|expense'];
    for (var i = 0; i < 2000; i++) {
      samples.add(String.fromCharCodes(
          List.generate(rnd.nextInt(40), (_) => 32 + rnd.nextInt(300))));
    }
    for (final s in samples) {
      expect(fnv1a64(s), old(s), reason: s);
    }
  });
}
