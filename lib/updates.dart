import 'dart:convert';

import 'package:http/http.dart' as http;

/// Dirección de la versión web (sirve desde cualquier PC).
const webAppUrl = 'https://app-gastos-4b280.web.app';

/// Página con la última APK (si no se sabe el enlace directo).
const releasesUrl = 'https://github.com/JuanPaillaguala/App-gastos/releases/latest';

/// Enlace directo a la última APK (se completa al revisar actualizaciones).
String apkUrl = releasesUrl;

/// Número de la última versión publicada de la APK (null si no hay conexión).
/// La web publica apk.json con el número y el enlace de descarga.
Future<int?> fetchLatestApkBuild() async {
  try {
    final r = await http
        .get(Uri.parse('$webAppUrl/apk.json?t=${DateTime.now().millisecondsSinceEpoch}'))
        .timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) return null;
    final j = jsonDecode(r.body);
    if (j['url'] is String) apkUrl = j['url'] as String;
    final b = j['build'];
    return b is int ? b : int.tryParse('$b');
  } catch (_) {
    return null;
  }
}
