import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../categories.dart';
import '../data.dart';
import '../format.dart';
import '../logic.dart';
import 'categories_screen.dart';

enum SplitMode { equal, percent, exact }

class ExpenseFormScreen extends StatefulWidget {
  final Group group;
  final Expense? expense;
  const ExpenseFormScreen({super.key, required this.group, this.expense});

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  final _desc = TextEditingController();
  final _amount = TextEditingController();
  late DateTime _date;
  late String _category;
  late String _paidBy;
  SplitMode _mode = SplitMode.equal;
  late Set<String> _included; // para modo igual
  bool _income = false; // solo finanzas personales
  final _extraCats = <Category>[]; // categorías creadas en esta pantalla
  final _pct = <String, TextEditingController>{};
  final _exact = <String, TextEditingController>{};

  Group get g => widget.group;
  List<String> get people => g.members;
  bool get personal => g.personal;

  List<Category> get _cats => _income
      ? incomeCategories
      : [...categories, ...g.customCategories, ..._extraCats];

  @override
  void initState() {
    super.initState();
    final e = widget.expense;
    for (final u in people) {
      _pct[u] = TextEditingController();
      _exact[u] = TextEditingController();
    }
    if (e == null) {
      _date = DateTime.now();
      _category = 'supermercado';
      _paidBy = me.uid;
      _included = people.toSet();
      _setEqualPercents();
    } else {
      _income = e.isIncome;
      _desc.text = e.description;
      _amount.text = thousands(e.amount);
      _date = e.date;
      _category = e.category;
      _paidBy = people.contains(e.paidBy) ? e.paidBy : me.uid;
      _mode = SplitMode.values.firstWhere((m) => m.name == e.splitMode,
          orElse: () => SplitMode.exact);
      _included = e.splits.keys.toSet().intersection(people.toSet());
      for (final u in people) {
        _exact[u]!.text = e.splits[u] == null ? '' : thousands(e.splits[u]!);
        final p = e.percents[u];
        _pct[u]!.text = p == null ? '' : _fmtPct(p);
      }
      if (e.percents.isEmpty) _setEqualPercents();
    }
  }

  String _fmtPct(double p) =>
      p == p.roundToDouble() ? p.toInt().toString() : p.toStringAsFixed(1);

  void _setEqualPercents() {
    final n = people.length;
    for (final u in people) {
      _pct[u]!.text = _fmtPct(100 / n);
    }
  }

  int get _total => parseMoney(_amount.text) ?? 0;

  double _pctOf(String u) =>
      double.tryParse(_pct[u]!.text.replaceAll(',', '.')) ?? 0;

  /// Calcula el reparto actual o devuelve un mensaje de error.
  (Map<String, int>?, String?) _computeSplits() {
    final total = _total;
    if (total <= 0) return (null, 'Ingresa un monto');
    switch (_mode) {
      case SplitMode.equal:
        final uids = people.where(_included.contains).toList();
        if (uids.isEmpty) return (null, 'Elige al menos una persona');
        return (splitEqual(total, uids), null);
      case SplitMode.percent:
        final sum = people.fold<double>(0, (s, u) => s + _pctOf(u));
        if ((sum - 100).abs() > 0.01) {
          return (null, 'Los porcentajes suman ${_fmtPct(sum)}%, deben sumar 100%');
        }
        return (splitPercent(total, {for (final u in people) u: _pctOf(u)}), null);
      case SplitMode.exact:
        final m = {
          for (final u in people)
            if ((parseMoney(_exact[u]!.text) ?? 0) > 0)
              u: parseMoney(_exact[u]!.text)!
        };
        final sum = m.values.fold(0, (a, b) => a + b);
        if (sum != total) {
          final diff = total - sum;
          return (
            null,
            diff > 0
                ? 'Faltan ${money(diff)} por asignar'
                : 'Te pasaste por ${money(-diff)}'
          );
        }
        return (m, null);
    }
  }

  void _preset(Set<String> who) => setState(() {
        _mode = SplitMode.equal;
        _included = who;
      });

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _date = d);
  }

  void _save() {
    var (splits, err) = _computeSplits();
    if (personal && _total > 0) {
      splits = _income ? <String, int>{} : {me.uid: _total};
      err = null;
    }
    if (_desc.text.trim().isEmpty) {
      _snack('Escribe una descripción');
      return;
    }
    if (splits == null) {
      _snack(err!);
      return;
    }
    Repo.saveExpense(g.id, widget.expense?.id, {
      'type': _income ? 'income' : 'expense',
      'description': _desc.text.trim(),
      'amount': _total,
      'currency': g.currency,
      'paidBy': personal ? me.uid : _paidBy,
      'splits': splits,
      'splitMode': _mode.name,
      'percents': _mode == SplitMode.percent
          ? {for (final u in people) if (_pctOf(u) > 0) u: _pctOf(u)}
          : <String, double>{},
      'category': _cats.any((c) => c.id == _category)
          ? _category
          : (_income ? 'otros_ingresos' : 'otros'),
      'date': Timestamp.fromDate(
          DateTime(_date.year, _date.month, _date.day, 12)),
    });
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar gasto?'),
        content: Text('"${widget.expense!.description}" se borrará para todos.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok == true && mounted) {
      Repo.deleteExpense(g.id, widget.expense!.id);
      Navigator.pop(context);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (preview, err) = _computeSplits();
    final others = people.where((u) => u != _paidBy).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.expense == null
            ? (personal ? 'Nuevo movimiento' : 'Nuevo gasto')
            : 'Editar'),
        actions: [
          if (widget.expense != null)
            IconButton(
                tooltip: 'Eliminar',
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline)),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check),
              label: const Text('Guardar')),
        ),
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (personal) ...[
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Gasto'), icon: Icon(Icons.remove_circle_outline)),
              ButtonSegment(value: true, label: Text('Ingreso'), icon: Icon(Icons.add_circle_outline)),
            ],
            selected: {_income},
            onSelectionChanged: (v) => setState(() {
              _income = v.first;
              _category = _income ? 'sueldo' : 'supermercado';
            }),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _desc,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
              labelText: 'Descripción', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amount,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, _ThousandsFormatter()],
          style: theme.textTheme.headlineSmall,
          decoration: const InputDecoration(
              labelText: 'Monto', prefixText: '\$ ', border: OutlineInputBorder()),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(shortDate(_date)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<String>(
              key: ValueKey('cat-$_income-${_extraCats.length}'),
              initialValue: _cats.any((c) => c.id == _category) ? _category : _cats.last.id,
              isExpanded: true,
              decoration: const InputDecoration(
                  labelText: 'Categoría', border: OutlineInputBorder(), isDense: true),
              items: [
                for (final c in _cats)
                  DropdownMenuItem(
                      value: c.id,
                      child: Row(children: [
                        Icon(c.icon, size: 18),
                        const SizedBox(width: 8),
                        Flexible(child: Text(c.name, overflow: TextOverflow.ellipsis)),
                      ])),
                if (!_income)
                  const DropdownMenuItem(
                      value: '__new__',
                      child: Row(children: [
                        Icon(Icons.add, size: 18),
                        SizedBox(width: 8),
                        Text('Nueva categoría...'),
                      ])),
              ],
              onChanged: (v) async {
                if (v == '__new__') {
                  final c = await showNewCategoryDialog(context, g);
                  setState(() {
                    if (c != null) {
                      _extraCats.add(c);
                      _category = c.id;
                    }
                  });
                } else {
                  setState(() => _category = v!);
                }
              },
            ),
          ),
        ]),
        if (!personal) ..._sharedSection(theme, preview, err, others),
        const SizedBox(height: 24),
      ]),
    );
  }

  List<Widget> _sharedSection(ThemeData theme, Map<String, int>? preview,
      String? err, List<String> others) {
    return [
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _paidBy,
          decoration: const InputDecoration(
              labelText: 'Pagó', border: OutlineInputBorder()),
          items: [
            for (final u in people)
              DropdownMenuItem(value: u, child: Text(g.nameOf(u))),
          ],
          onChanged: (v) => setState(() => _paidBy = v!),
        ),
        const SizedBox(height: 20),
        Text('¿Cómo se divide?', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          if (people.length > 1)
            ActionChip(
                avatar: const Icon(Icons.balance, size: 18),
                label: const Text('Partes iguales'),
                onPressed: () => _preset(people.toSet())),
          ActionChip(
              avatar: const Icon(Icons.person, size: 18),
              label: Text(_paidBy == me.uid
                  ? 'Personal (solo mío)'
                  : 'Personal de ${g.nameOf(_paidBy)}'),
              onPressed: () => _preset({_paidBy})),
          for (final o in others)
            ActionChip(
                avatar: const Icon(Icons.arrow_forward, size: 18),
                label: Text('100% ${g.nameOf(o)}'),
                onPressed: () => _preset({o})),
        ]),
        const SizedBox(height: 12),
        SegmentedButton<SplitMode>(
          segments: const [
            ButtonSegment(value: SplitMode.equal, label: Text('Iguales')),
            ButtonSegment(value: SplitMode.percent, label: Text('%')),
            ButtonSegment(value: SplitMode.exact, label: Text('Montos')),
          ],
          selected: {_mode},
          onSelectionChanged: (s) => setState(() => _mode = s.first),
        ),
        const SizedBox(height: 8),
        for (final u in people) _splitRow(u, preview),
        const SizedBox(height: 8),
        if (err != null && _total > 0)
          Text(err, style: TextStyle(color: theme.colorScheme.error)),
        if (preview != null && preview.length == 1 && preview.containsKey(_paidBy))
          Text('Gasto personal: no genera deuda, pero cuenta en los resúmenes.',
              style: theme.textTheme.bodySmall),
    ];
  }

  Widget _splitRow(String u, Map<String, int>? preview) {
    final share = preview?[u];
    switch (_mode) {
      case SplitMode.equal:
        return CheckboxListTile(
          value: _included.contains(u),
          title: Text(g.nameOf(u)),
          secondary: Text(share == null ? '' : money(share)),
          controlAffinity: ListTileControlAffinity.leading,
          onChanged: (v) => setState(() {
            v == true ? _included.add(u) : _included.remove(u);
          }),
        );
      case SplitMode.percent:
        return ListTile(
          title: Text(g.nameOf(u)),
          subtitle: Text(share == null ? '' : money(share)),
          trailing: SizedBox(
            width: 90,
            child: TextField(
              controller: _pct[u],
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.end,
              decoration: const InputDecoration(suffixText: '%', isDense: true),
              onChanged: (_) => setState(() {}),
            ),
          ),
        );
      case SplitMode.exact:
        return ListTile(
          title: Text(g.nameOf(u)),
          trailing: SizedBox(
            width: 130,
            child: TextField(
              controller: _exact[u],
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, _ThousandsFormatter()],
              textAlign: TextAlign.end,
              decoration: const InputDecoration(prefixText: '\$ ', isDense: true),
              onChanged: (_) => setState(() {}),
            ),
          ),
        );
    }
  }
}

/// Muestra "12.500" mientras se escribe.
class _ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldV, TextEditingValue newV) {
    final n = parseMoney(newV.text);
    if (n == null) return newV.copyWith(text: '');
    final t = thousands(n);
    return TextEditingValue(
        text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}
