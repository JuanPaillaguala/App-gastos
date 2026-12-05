import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../format.dart';
import '../logic.dart';
import '../splitwise.dart';

const _ignore = '__ignorar__';

class ImportSplitwiseScreen extends StatefulWidget {
  final Group group;
  const ImportSplitwiseScreen({super.key, required this.group});
  @override
  State<ImportSplitwiseScreen> createState() => _ImportSplitwiseScreenState();
}

class _ImportSplitwiseScreenState extends State<ImportSplitwiseScreen> {
  SwFile? _file;
  String? _fileName;
  String? _error;
  final _map = <String, String>{};
  late String _fallback;
  Set<String> _already = {};
  bool _busy = false;

  Group get g => widget.group;

  @override
  void initState() {
    super.initState();
    _fallback = me.uid;
  }

  Future<void> _pick() async {
    setState(() => _error = null);
    try {
      final files = await FilePicker.pickFiles();
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      final parsed = parseSplitwise(utf8.decode(bytes, allowMalformed: true));
      final already = await Repo.importedKeys(g.id);
      _map.clear();
      for (var i = 0; i < parsed.people.length; i++) {
        _map[parsed.people[i]] = _guess(parsed.people[i], i);
      }
      setState(() {
        _file = parsed;
        _fileName = files.first.name;
        _already = already;
      });
    } catch (e) {
      setState(() => _error = 'No se pudo leer el archivo: $e');
    }
  }

  /// Intenta adivinar a qué miembro corresponde un nombre de Splitwise.
  String _guess(String name, int index) {
    final n = name.toLowerCase();
    for (final u in g.members) {
      final info = g.info[u];
      if (info == null) continue;
      final first = info.name.toLowerCase().split(' ').first;
      if (first.isNotEmpty && n.contains(first)) return u;
      final mailUser = info.email.split('@').first.toLowerCase();
      if (mailUser.isNotEmpty && mailUser.contains(n.split(' ').first)) return u;
    }
    return index < g.members.length ? g.members[index] : _ignore;
  }

  Map<String, String> get _activeMap =>
      {for (final e in _map.entries) if (e.value != _ignore) e.key: e.value};

  List<(SwRow, Converted)> _convertAll() {
    final out = <(SwRow, Converted)>[];
    for (final r in _file!.rows) {
      if (_already.contains(r.key)) continue;
      for (final c in convertRow(r, _activeMap, _fallback)) {
        out.add((r, c));
      }
    }
    return out;
  }

  Future<void> _import() async {
    final items = _convertAll();
    setState(() => _busy = true);
    try {
      await Repo.bulkAdd(g.id, [
        for (final (r, c) in items)
          {
            'type': c.type,
            'description': c.type == 'payment' ? 'Pago' : r.description,
            'amount': c.amount,
            'currency': g.currency,
            'paidBy': c.paidBy,
            'splits': c.splits,
            'splitMode': 'exact',
            'percents': <String, double>{},
            'category': c.type == 'payment' ? 'pago' : mapCategory(r.category),
            'date': Timestamp.fromDate(r.date),
            'importKey': r.key,
            'source': 'splitwise',
          }
      ], source: 'Splitwise');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Se importaron ${items.length} registros.')));
      Navigator.pop(context);
    } catch (e) {
      setState(() {
        _busy = false;
        _error = 'Error al importar (¿hay conexión?): $e';
      });
    }
  }

  Future<void> _recategorize() async {
    setState(() => _busy = true);
    try {
      final n = await Repo.recategorize(g.id, {
        for (final r in _file!.rows)
          if (_already.contains(r.key) && !r.isPayment) r.key: mapCategory(r.category)
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Se actualizaron $n gastos.')));
    } catch (e) {
      setState(() => _error = 'No se pudo actualizar: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = _file;
    return Scaffold(
      appBar: AppBar(title: const Text('Importar de Splitwise')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (f == null) ...[
          const Text('Cómo obtener el archivo:', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text(
              '1. Abre Splitwise (mejor desde la web, splitwise.com).\n'
              '2. Entra al grupo y busca "Exportar como hoja de cálculo" '
              '(en la web está en el menú del grupo, con el ícono de engranaje).\n'
              '3. Guarda el archivo .csv en el celular.\n'
              '4. Toca el botón de abajo y elígelo.\n\n'
              'Puedes importar el mismo archivo dos veces: los gastos repetidos se saltan.'),
          const SizedBox(height: 24),
          FilledButton.icon(
              onPressed: _pick,
              icon: const Icon(Icons.upload_file),
              label: const Text('Elegir archivo CSV')),
        ],
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        if (f != null) ..._preview(f, theme),
      ]),
    );
  }

  List<Widget> _preview(SwFile f, ThemeData theme) {
    final conv = _convertAll();
    final expenses = conv.where((c) => c.$2.type == 'expense').length;
    final payments = conv.length - expenses;
    final skippedDup = f.rows.where((r) => _already.contains(r.key)).length;
    final net = netBalances([
      for (final (_, c) in conv)
        {'amount': c.amount, 'paidBy': c.paidBy, 'splits': c.splits}
    ]);
    final currencies = f.rows.map((r) => r.currency).where((c) => c.isNotEmpty).toSet();
    return [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.description),
        title: Text(_fileName ?? ''),
        subtitle: Text('${f.rows.length} filas'),
        trailing: TextButton(onPressed: _pick, child: const Text('Cambiar')),
      ),
      if (currencies.any((c) => c.toUpperCase() != 'CLP'))
        Text('El archivo dice moneda ${currencies.join(', ')}. '
            'Los montos se importan tal cual, como pesos chilenos.',
            style: theme.textTheme.bodySmall),
      const SizedBox(height: 8),
      Text('¿Quién es quién?', style: theme.textTheme.titleMedium),
      for (final p in f.people)
        Row(children: [
          Expanded(child: Text(p)),
          const Icon(Icons.arrow_forward, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<String>(
              isExpanded: true,
              value: _map[p],
              items: [
                for (final u in g.members)
                  DropdownMenuItem(value: u, child: Text(g.nameOf(u, youAsTu: false))),
                const DropdownMenuItem(value: _ignore, child: Text('Ignorar')),
              ],
              onChanged: (v) => setState(() => _map[p] = v!),
            ),
          ),
        ]),
      const SizedBox(height: 12),
      Row(children: [
        const Expanded(child: Text('Gastos sin deuda (personales) se asignan a:')),
        DropdownButton<String>(
          value: _fallback,
          items: [
            for (final u in g.members)
              DropdownMenuItem(value: u, child: Text(g.nameOf(u, youAsTu: false))),
          ],
          onChanged: (v) => setState(() => _fallback = v!),
        ),
      ]),
      const Divider(height: 32),
      Text('Se van a importar $expenses gastos y $payments pagos.'),
      if (skippedDup > 0) ...[
        Text('$skippedDup filas ya estaban importadas y se saltan.'),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy ? null : _recategorize,
          icon: const Icon(Icons.category),
          label: const Text('Actualizar categorías de lo ya importado'),
        ),
        Text('Útil si importaste antes de que existieran subcategorías como Luz o Agua.',
            style: theme.textTheme.bodySmall),
      ],
      const SizedBox(height: 8),
      Text('Saldo que dejará la importación:', style: theme.textTheme.titleSmall),
      for (final u in g.members)
        Text('  ${g.nameOf(u, youAsTu: false)}: '
            '${(net[u] ?? 0) >= 0 ? '+' : '-'}${money((net[u] ?? 0).abs())}'),
      const SizedBox(height: 4),
      Text('Debería coincidir con el saldo que muestra Splitwise para ese grupo.',
          style: theme.textTheme.bodySmall),
      const SizedBox(height: 24),
      FilledButton.icon(
        onPressed: _busy || conv.isEmpty ? null : _import,
        icon: _busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.download_done),
        label: Text(_busy ? 'Importando...' : 'Importar'),
      ),
    ];
  }
}
