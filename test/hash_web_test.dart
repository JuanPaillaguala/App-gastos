import 'package:app/hash.dart';
import 'package:flutter_test/flutter_test.dart';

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

}
