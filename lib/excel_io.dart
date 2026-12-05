import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'categories.dart';
import 'data.dart';
import 'excel_format.dart';

const _xlsxMime =
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

SheetSpec specFor(Group g) => SheetSpec(
      g.name,
      g.personal,
      [
        for (final u in g.members)
          Person(u, g.nameOf(u, youAsTu: false), g.info[u]?.email ?? ''),
      ],
      [
        ...categories,
        ...g.customCategories,
        if (g.personal) ...incomeCategories,
      ],
      me.uid,
    );

String _stamp() {
  final n = DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

Future<void> _share(List<int> bytes, String name, String subject) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$name');
  await file.writeAsBytes(Uint8List.fromList(bytes));
  await SharePlus.instance.share(ShareParams(
    files: [XFile(file.path, mimeType: _xlsxMime)],
    subject: subject,
  ));
}

String _safe(String s) => s.replaceAll(RegExp(r'[^\w\- ]'), '').trim().replaceAll(' ', '-');

Future<void> shareTemplate(Group g) =>
    _share(buildTemplate(specFor(g)), 'plantilla-${_safe(g.name)}.xlsx',
        'Plantilla de gastos');

/// Descarga todos los movimientos de los grupos en un Excel (una hoja por grupo).
Future<void> shareExport(List<Group> groups) async {
  final data = <(SheetSpec, List<Map<String, dynamic>>)>[];
  for (final g in groups) {
    final list = await Repo.allExpenses(g.id);
    data.add((
      specFor(g),
      [
        for (final e in list)
          {
            ...e.raw,
            'date': (e.raw['date'] as Timestamp?)?.toDate() ?? e.date,
          }
      ]
    ));
  }
  final name = groups.length == 1
      ? 'gastos-${_safe(groups.first.name)}-${_stamp()}.xlsx'
      : 'respaldo-gastos-${_stamp()}.xlsx';
  await _share(buildExport(data), name, 'Gastos en Excel');
}
