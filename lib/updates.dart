import 'dart:convert';

import 'package:http/http.dart' as http;

/// Dirección de la versión web (sirve desde cualquier PC).
const webAppUrl = 'https://app-gastos-4b280.web.app';

/// Última APK, publicada junto con la web en cada versión nueva.
const apkUrl = '$webAppUrl/gastos.apk';

/// Número de la última versión publicada de la APK (null si no hay conexión).
Future<int?> fetchLatestApkBuild() async {
  try {
    final r = await http
        .get(Uri.parse('$webAppUrl/apk.json?t=${DateTime.now().millisecondsSinceEpoch}'))
        .timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) return null;
    final b = jsonDecode(r.body)['build'];
    return b is int ? b : int.tryParse('$b');
  } catch (_) {
    return null;
  }
}
