import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../excel_format.dart';
import '../excel_io.dart';
import '../format.dart';

class ExcelImportScreen extends StatefulWidget {
  final Group group;
  const ExcelImportScreen({super.key, required this.group});
  @override
  State<ExcelImportScreen> createState() => _ExcelImportScreenState();
}

class _ExcelImportScreenState extends State<ExcelImportScreen> {
  List<ParsedRow>? _rows;
  Set<String> _already = {};
  String? _error;
  String? _fileName;
  bool _busy = false;

  Group get g => widget.group;

  Future<void> _pick() async {
    setState(() => _error = null);
    try {
      final files = await FilePicker.pickFiles();
      if (files.isEmpty) return;
      final f = files.first;
      if (!f.name.toLowerCase().endsWith('.xlsx')) {
        setState(() => _error =
            'El archivo debe ser .xlsx (Excel). Si lo tienes en Google Sheets, descárgalo como Excel.');
        return;
      }
      final bytes = await f.readAsBytes();
      final rows = parseWorkbook(bytes, specFor(g));
      final already = await Repo.importedKeys(g.id);
      setState(() {
        _rows = rows;
        _already = already;
        _fileName = f.name;
      });
    } catch (e) {
      setState(() => _error = 'No se pudo leer el archivo: $e');
    }
  }

  List<ParsedRow> get _toImport =>
      (_rows ?? []).where((r) => r.ok && !_already.contains(r.key)).toList();

  Future<void> _import() async {
    final items = _toImport;
    setState(() => _busy = true);
    try {
      await Repo.bulkAdd(g.id, [
        for (final r in items)
          {
            'type': r.type,
            'description': r.description,
            'amount': r.amount,
            'currency': g.currency,
            'paidBy': r.paidBy,
            'splits': r.splits,
            'splitMode': r.splitMode,
            'percents': r.percents,
            'category': r.category,
            'date': Timestamp.fromDate(
                DateTime(r.date!.year, r.date!.month, r.date!.day, 12)),
            'importKey': r.key,
            'source': 'excel',
          }
      ], source: 'Excel');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Se cargaron ${items.length} movimientos.')));
      Navigator.pop(context);
    } catch (e) {
      setState(() {
        _busy = false;
        _error = 'Error al guardar (¿hay conexión?): $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = _rows;
    return Scaffold(
      appBar: AppBar(title: const Text('Cargar desde Excel')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (rows == null) ...[
          const Text(
              '1. Descarga la plantilla (botón de abajo) y ábrela en Excel o Google Sheets.\n'
              '2. Llena una fila por gasto. La hoja "Instrucciones" explica cada columna.\n'
              '3. Guarda como .xlsx y elígelo aquí.\n\n'
              'Antes de guardar vas a ver un resumen y los errores, si hay.'),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => shareTemplate(g),
            icon: const Icon(Icons.description),
            label: const Text('Descargar plantilla'),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.upload_file),
            label: const Text('Elegir archivo Excel'),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        if (rows != null) ..._preview(rows, theme),
      ]),
    );
  }

  List<Widget> _preview(List<ParsedRow> rows, ThemeData theme) {
    final ok = _toImport;
    final errors = rows.where((r) => !r.ok).toList();
    final dup = rows.where((r) => r.ok && _already.contains(r.key)).length;
    final warnings = rows.where((r) => r.ok && r.warning != null).toList();
    final total = ok.where((r) => r.type == 'expense').fold(0, (a, r) => a + r.amount);
    return [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.table_chart),
        title: Text(_fileName ?? ''),
        subtitle: Text('${rows.length} filas con datos'),
        trailing: TextButton(onPressed: _pick, child: const Text('Cambiar')),
      ),
      Text('Se van a cargar ${ok.length} movimientos (gastos por ${money(total)}).',
          style: theme.textTheme.titleMedium),
      if (dup > 0) Text('$dup filas ya estaban cargadas y se saltan.'),
      if (errors.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text('${errors.length} filas con error (no se cargan):',
            style: TextStyle(color: theme.colorScheme.error, fontWeight: FontWeight.bold)),
        for (final e in errors.take(30))
          Text('Fila ${e.line}: ${e.error}',
              style: TextStyle(color: theme.colorScheme.error)),
        if (errors.length > 30) Text('... y ${errors.length - 30} más'),
      ],
      if (warnings.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text('Avisos:', style: theme.textTheme.titleSmall),
        for (final w in warnings.take(20)) Text('Fila ${w.line}: ${w.warning}'),
      ],
      const SizedBox(height: 12),
      for (final r in ok.take(5))
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(r.description),
          subtitle: Text(shortDate(r.date!)),
          trailing: Text(money(r.amount)),
        ),
      if (ok.length > 5) Text('... y ${ok.length - 5} más'),
      const SizedBox(height: 24),
      FilledButton.icon(
        onPressed: _busy || ok.isEmpty ? null : _import,
        icon: _busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.check),
        label: Text(_busy ? 'Guardando...' : 'Cargar ${ok.length} movimientos'),
      ),
    ];
  }
}
