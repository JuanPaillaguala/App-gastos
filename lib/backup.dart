import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'categories.dart';
import 'data.dart';

String _csv(String s) =>
    s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;

/// Genera un CSV con todos los gastos y pagos de los grupos indicados y abre
/// el menú de compartir (Drive, correo, WhatsApp, guardar en archivos...).
Future<void> exportBackup(List<Group> groups) async {
  final b = StringBuffer(
      'grupo,fecha,tipo,descripcion,categoria,monto,moneda,pagado_por,reparto\n');
  for (final g in groups) {
    final list = await Repo.allExpenses(g.id);
    for (final e in list) {
      final reparto = e.splits.entries
          .map((s) => '${g.nameOf(s.key, youAsTu: false)}: ${s.value}')
          .join('; ');
      b.writeln([
        g.name,
        '${e.date.year}-${e.date.month.toString().padLeft(2, '0')}-${e.date.day.toString().padLeft(2, '0')}',
        e.type == 'payment' ? 'pago' : 'gasto',
        e.description,
        categoryById(e.category).name,
        e.amount.toString(),
        g.currency,
        g.nameOf(e.paidBy, youAsTu: false),
        reparto,
      ].map(_csv).join(','));
    }
  }
  final dir = await getTemporaryDirectory();
  final now = DateTime.now();
  final name =
      'respaldo-gastos-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.csv';
  final file = File('${dir.path}/$name');
  // BOM para que Excel abra bien los acentos.
  await file.writeAsString('﻿$b');
  await SharePlus.instance.share(ShareParams(
    files: [XFile(file.path, mimeType: 'text/csv')],
    subject: 'Respaldo app Gastos',
  ));
}
