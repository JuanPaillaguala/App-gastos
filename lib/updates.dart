import 'dart:convert';

import 'package:http/http.dart' as http;

/// Dirección de la versión web (sirve desde cualquier PC).
const webAppUrl = 'https://app-gastos-4b280.web.app';

/// Repositorio donde se publican las APK (debe coincidir con el de GitHub y
/// con la redirección /gastos.apk de firebase.json).
const repoUrl = 'https://github.com/JuanPaillaguala/App-gastos';

/// Enlace fijo a la última APK: cada versión sube también "gastos.apk", así que
/// este enlace siempre descarga la más reciente.
const apkUrl = '$repoUrl/releases/latest/download/gastos.apk';

/// Número de la última versión publicada de la APK (null si no hay conexión).
/// La web publica apk.json con el número y el enlace de descarga.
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
