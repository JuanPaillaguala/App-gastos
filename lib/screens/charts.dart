import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../categories.dart';
import '../data.dart';
import '../format.dart';
import '../stats.dart';

/// Paleta categórica validada (claro / oscuro), en orden fijo.
const _light = [
  Color(0xFF257DE0), Color(0xFFF47230), Color(0xFF00B894), Color(0xFFF2A600),
  Color(0xFFEE7FAC), Color(0xFF008A17), Color(0xFF6A4CE2), Color(0xFF9E9E9E),
];
const _dark = [
  Color(0xFF338CED), Color(0xFFE76624), Color(0xFF00A888), Color(0xFFD28E05),
  Color(0xFFE24D8B), Color(0xFF0AAC23), Color(0xFF9887EF), Color(0xFF8A8A8A),
];

const _monthShort = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/// Un gasto reducido a lo que se grafica.
class _Item {
  final DateTime month;
  final DateTime date;
  final Category cat; // subcategoría o familia
  final Category family;
  final int amount;
  final bool income;
  final String description;
  final String group;
  _Item(this.date, this.cat, this.family, this.amount, this.income,
      this.description, this.group)
      : month = DateTime(date.year, date.month);
}

/// Una porción del gráfico (familia, subcategoría o "Otras").
class _Slice {
  final String id;
  final String name;
  final IconData icon;
  final int value;
  final Category? cat;
  _Slice(this.id, this.name, this.icon, this.value, this.cat);
}

class ChartsScreen extends StatefulWidget {
  final List<Group> groups;
  final String? initialScope;
  const ChartsScreen({super.key, required this.groups, this.initialScope});
  @override
  State<ChartsScreen> createState() => _ChartsScreenState();
}

class _ChartsScreenState extends State<ChartsScreen> {
  static const _mine = '__mine__';
  String _scope = _mine;
  late DateTime _from;
  late DateTime _to;
  String _preset = 'mes';
  bool _subLevel = false; // false = familias, true = subcategorías
  Category? _family; // si se entró a una familia
  String? _selected; // id de la porción seleccionada

  @override
  void initState() {
    super.initState();
    if (widget.initialScope != null) _scope = widget.initialScope!;
    _applyPreset('mes');
  }

  void _applyPreset(String p) {
    final now = DateTime.now();
    final cur = DateTime(now.year, now.month);
    _preset = p;
    switch (p) {
      case 'mes':
        _from = cur;
        _to = cur;
      case 'pasado':
        _from = DateTime(cur.year, cur.month - 1);
        _to = _from;
      case '3':
        _from = DateTime(cur.year, cur.month - 2);
        _to = cur;
      case '6':
        _from = DateTime(cur.year, cur.month - 5);
        _to = cur;
      case '12':
        _from = DateTime(cur.year, cur.month - 11);
        _to = cur;
      case 'anio':
        _from = DateTime(cur.year, 1);
        _to = cur;
    }
    _selected = null;
  }

  bool _inRange(DateTime m) => !m.isBefore(_from) && !m.isAfter(_to);

  int get _monthCount => (_to.year - _from.year) * 12 + _to.month - _from.month + 1;

  Iterable<Group> get _scoped =>
      widget.groups.where((g) => _scope == _mine || _scope == g.id);

  /// Totales por mes y categoría, leídos de los totales guardados de cada
  /// grupo (no lee los gastos uno por uno).
  List<_Item> _items() {
    final out = <_Item>[];
    for (final g in _scoped) {
      for (final mk in g.stats.months) {
        final m = monthFromKey(mk);
        void add(Map<String, int> byCat, bool income) {
          byCat.forEach((id, v) {
            if (v == 0) return;
            final cat = categoryById(id, g.customCategories);
            out.add(_Item(m, cat, familyOf(cat, g.customCategories), v, income, '', g.name));
          });
        }

        // "Mis gastos": solo mi parte. Un grupo: el total.
        add(g.stats.byCategory(mk, uid: _scope == _mine ? me.uid : null), false);
        add(g.stats.income(mk), true);
      }
    }
    return out;
  }

  /// Agrupa los gastos según el nivel elegido (familias o subcategorías).
  List<_Slice> _slices(Iterable<_Item> items) {
    final m = <String, _Slice>{};
    for (final i in items) {
      final c = (_subLevel || _family != null) ? i.cat : i.family;
      final name = c.id == i.family.id && (_subLevel || _family != null) && c.parent == null
          ? '${c.name} (general)'
          : c.name;
      final prev = m[c.id];
      m[c.id] = _Slice(c.id, name, c.icon, (prev?.value ?? 0) + i.amount, c);
    }
    return m.values.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  bool _matches(_Item i, String id) => i.cat.id == id || (i.family.id == id && !_subLevel && _family == null);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Gráficos')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: _content(theme),
      ),
    );
  }

  List<Widget> _content(ThemeData theme) {
    final all = _items();
    final inRange = all.where((i) => _inRange(i.month)).toList();
    var expenses = inRange.where((i) => !i.income).toList();
    if (_family != null) {
      expenses = expenses.where((i) => i.family.id == _family!.id).toList();
    }
    final income = inRange.where((i) => i.income).fold(0, (a, i) => a + i.amount);
    final total = expenses.fold(0, (a, i) => a + i.amount);
    final slices = _slices(expenses);
    final selected = slices.where((s) => s.id == _selected).firstOrNull;

    return [
      _scopePicker(),
      const SizedBox(height: 8),
      _periodPicker(theme),
      const SizedBox(height: 12),
      _hero(theme, all, total, income),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
          child: Text(_family == null ? 'Por categoría' : _family!.name,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ),
        if (_family == null)
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: const [
              ButtonSegment(value: false, label: Text('Familias')),
              ButtonSegment(value: true, label: Text('Detalle')),
            ],
            selected: {_subLevel},
            onSelectionChanged: (v) => setState(() {
              _subLevel = v.first;
              _selected = null;
            }),
          ),
      ]),
      if (_family != null)
        Align(
          alignment: Alignment.centerLeft,
          child: InputChip(
            avatar: Icon(_family!.icon, size: 18),
            label: Text('Solo ${_family!.name}'),
            onDeleted: () => setState(() {
              _family = null;
              _selected = null;
            }),
          ),
        ),
      const SizedBox(height: 8),
      if (slices.isEmpty)
        const Padding(
          padding: EdgeInsets.all(32),
          child: Text('Sin gastos en este período.', textAlign: TextAlign.center),
        )
      else ...[
        _donut(theme, slices, total, selected),
        const SizedBox(height: 8),
        ..._legend(theme, slices, total),
      ],
      const SizedBox(height: 24),
      ..._evolution(theme, all, selected),
      if (selected != null) ...[
        const SizedBox(height: 24),
        _DetailList(
          key: ValueKey('$_scope-$_from-$_to-${selected.id}-$_subLevel-${_family?.id}'),
          groups: _scoped.toList(),
          mine: _scope == _mine,
          from: _from,
          to: _to,
          matches: (cat, fam) => cat.id == selected.id ||
              (fam.id == selected.id && !_subLevel && _family == null),
          title: selected.name,
        ),
      ],
    ];
  }

  // ---------- Filtros ----------

  Widget _scopePicker() => DropdownButtonFormField<String>(
        initialValue: _scope,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Qué mirar', isDense: true),
        items: [
          const DropdownMenuItem(value: _mine, child: Text('Mis gastos (mi parte de todo)')),
          for (final g in widget.groups)
            DropdownMenuItem(
                value: g.id,
                child: Text(g.personal ? '${g.name} (personal)' : '${g.name} (total del grupo)')),
        ],
        onChanged: (v) => setState(() {
          _scope = v!;
          _selected = null;
          _family = null;
        }),
      );

  Widget _periodPicker(ThemeData theme) {
    const presets = [
      ('mes', 'Este mes'),
      ('pasado', 'Mes pasado'),
      ('3', '3 meses'),
      ('6', '6 meses'),
      ('12', '12 meses'),
      ('anio', 'Este año'),
    ];
    final label = _monthCount == 1
        ? monthTitle(_from)
        : '${_monthShort[_from.month - 1]} ${_from.year} – ${_monthShort[_to.month - 1]} ${_to.year} ($_monthCount meses)';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (id, name) in presets)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(name),
                selected: _preset == id,
                onSelected: (_) => setState(() => _applyPreset(id)),
              ),
            ),
          ChoiceChip(
            avatar: const Icon(Icons.date_range, size: 18),
            label: const Text('Elegir meses'),
            selected: _preset == 'custom',
            onSelected: (_) => _pickRange(),
          ),
        ]),
      ),
      const SizedBox(height: 4),
      Text(label, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
    ]);
  }

  Future<void> _pickRange() async {
    var from = _from, to = _to;
    final now = DateTime.now();
    final months = [
      for (var k = 0; k < 60; k++) DateTime(now.year, now.month - k)
    ];
    DropdownMenuItem<DateTime> item(DateTime m) =>
        DropdownMenuItem(value: m, child: Text(monthTitle(m)));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Elegir meses'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<DateTime>(
              initialValue: months.contains(from) ? from : months.last,
              decoration: const InputDecoration(labelText: 'Desde'),
              items: [for (final m in months) item(m)],
              onChanged: (v) => setD(() => from = v!),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<DateTime>(
              initialValue: months.contains(to) ? to : months.first,
              decoration: const InputDecoration(labelText: 'Hasta'),
              items: [for (final m in months) item(m)],
              onChanged: (v) => setD(() => to = v!),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Aplicar')),
          ],
        ),
      ),
    );
    if (ok == true) {
      setState(() {
        if (from.isAfter(to)) (from, to) = (to, from);
        _from = from;
        _to = to;
        _preset = 'custom';
        _selected = null;
      });
    }
  }

  // ---------- Resumen ----------

  Widget _hero(ThemeData theme, List<_Item> all, int total, int income) {
    String? sub;
    if (_monthCount == 1) {
      final prevM = DateTime(_from.year, _from.month - 1);
      final prev = all
          .where((i) => i.month == prevM && !i.income && (_family == null || i.family.id == _family!.id))
          .fold(0, (a, i) => a + i.amount);
      if (prev > 0) {
        final pct = ((total - prev) * 100 / prev).round();
        sub = '${pct >= 0 ? '▲' : '▼'} ${pct.abs()}% vs ${monthTitle(prevM)} (${money(prev)})';
      }
    } else {
      sub = 'Promedio ${money(total ~/ _monthCount)} por mes';
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_family == null ? 'Gastos' : 'Gastos en ${_family!.name}',
              style: theme.textTheme.labelLarge),
          Text(money(total),
              style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
          if (sub != null) Text(sub, style: theme.textTheme.bodySmall),
          if (income > 0 && _family == null) ...[
            const Divider(height: 20),
            Text('Ingresos ${money(income)} · ${income - total >= 0 ? 'Ahorro' : 'Déficit'} ${money((income - total).abs())}',
                style: theme.textTheme.bodyMedium),
          ],
        ]),
      ),
    );
  }

  // ---------- Dona ----------

  List<_Slice> _top(List<_Slice> slices) {
    if (slices.length <= 8) return slices;
    final rest = slices.skip(7).fold(0, (a, s) => a + s.value);
    return [...slices.take(7), _Slice('__otras__', 'Otras', Icons.more_horiz, rest, null)];
  }

  Widget _donut(ThemeData theme, List<_Slice> slices, int total, _Slice? selected) {
    final palette = theme.brightness == Brightness.dark ? _dark : _light;
    final top = _top(slices);
    return SizedBox(
      height: 230,
      child: Stack(alignment: Alignment.center, children: [
        PieChart(PieChartData(
          startDegreeOffset: -90, // la más grande parte arriba, en sentido horario
          sectionsSpace: 2,
          centerSpaceRadius: 68,
          pieTouchData: PieTouchData(
            touchCallback: (event, resp) {
              if (event is! FlTapUpEvent) return;
              final i = resp?.touchedSection?.touchedSectionIndex ?? -1;
              setState(() {
                if (i < 0 || i >= top.length || top[i].id == '__otras__') {
                  _selected = null;
                } else {
                  _selected = _selected == top[i].id ? null : top[i].id;
                }
              });
            },
          ),
          sections: [
            for (var i = 0; i < top.length; i++)
              PieChartSectionData(
                value: top[i].value.toDouble(),
                color: palette[i].withValues(
                    alpha: selected == null || selected.id == top[i].id ? 1 : 0.35),
                radius: selected?.id == top[i].id ? 44 : 36,
                showTitle: false,
              ),
          ],
        )),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 90),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(selected?.name ?? 'Total',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium),
            Text(money(selected?.value ?? total),
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            if (selected != null && total > 0)
              Text('${(selected.value * 100 / total).round()}%', style: theme.textTheme.bodySmall),
          ]),
        ),
      ]),
    );
  }

  List<Widget> _legend(ThemeData theme, List<_Slice> slices, int total) {
    final palette = theme.brightness == Brightness.dark ? _dark : _light;
    final colored = _top(slices).length;
    return [
      for (var i = 0; i < slices.length; i++)
        Builder(builder: (context) {
          final s = slices[i];
          final color = palette[i < colored - (slices.length > 8 ? 1 : 0) ? i : 7];
          final sel = _selected == s.id;
          final pct = total == 0 ? 0 : s.value * 100 / total;
          final canDrill = _family == null && !_subLevel && s.cat != null;
          return Material(
            color: sel ? theme.colorScheme.secondaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _selected = sel ? null : s.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Column(children: [
                  Row(children: [
                    Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
                    const SizedBox(width: 8),
                    Icon(s.icon, size: 18),
                    const SizedBox(width: 6),
                    Expanded(child: Text(s.name, overflow: TextOverflow.ellipsis)),
                    Text(money(s.value), style: const TextStyle(fontWeight: FontWeight.w600)),
                    SizedBox(
                      width: 44,
                      child: Text('${pct.round()}%',
                          textAlign: TextAlign.end, style: theme.textTheme.bodySmall),
                    ),
                    if (canDrill)
                      IconButton(
                        tooltip: 'Ver subcategorías',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () => setState(() {
                          _family = s.cat;
                          _selected = null;
                        }),
                      ),
                  ]),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: total == 0 ? 0 : s.value / slices.first.value,
                      minHeight: 4,
                      color: color,
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ]),
              ),
            ),
          );
        }),
    ];
  }

  // ---------- Evolución ----------

  List<Widget> _evolution(ThemeData theme, List<_Item> all, _Slice? selected) {
    // Si el período es de un mes, se muestran los 6 meses anteriores como contexto.
    final from = _monthCount < 3 ? DateTime(_to.year, _to.month - 5) : _from;
    final months = <DateTime>[];
    for (var m = from; !m.isAfter(_to); m = DateTime(m.year, m.month + 1)) {
      months.add(m);
    }
    bool include(_Item i) {
      if (i.income) return false;
      if (selected != null) return _matches(i, selected.id);
      if (_family != null) return i.family.id == _family!.id;
      return true;
    }

    final totals = [
      for (final m in months)
        all.where((i) => i.month == m && include(i)).fold(0, (a, i) => a + i.amount)
    ];
    final maxY = totals.fold(0, (a, b) => a > b ? a : b).toDouble();
    final palette = theme.brightness == Brightness.dark ? _dark : _light;
    final title = selected?.name ?? _family?.name ?? 'todos los gastos';
    final withData = totals.where((t) => t > 0).length;
    final avg = withData == 0 ? 0 : totals.fold(0, (a, b) => a + b) ~/ withData;
    return [
      Text('Evolución: $title',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      Text(
          selected == null
              ? 'Toca una categoría arriba para ver su evolución. Promedio ${money(avg)}/mes.'
              : 'Promedio ${money(avg)}/mes. Toca una barra para ver ese mes.',
          style: theme.textTheme.bodySmall),
      const SizedBox(height: 12),
      SizedBox(
        height: 200,
        child: BarChart(BarChartData(
          maxY: maxY == 0 ? 1 : maxY * 1.15,
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: theme.dividerColor.withValues(alpha: 0.4), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          extraLinesData: avg > 0
              ? ExtraLinesData(horizontalLines: [
                  HorizontalLine(
                    y: avg.toDouble(),
                    color: theme.colorScheme.onSurfaceVariant,
                    strokeWidth: 1,
                    dashArray: [4, 4],
                  ),
                ])
              : null,
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                getTitlesWidget: (v, meta) => v == meta.max
                    ? const SizedBox.shrink()
                    : Text(_short(v.round()), style: theme.textTheme.labelSmall),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  if (months.length > 12 && i % 2 == 1) return const SizedBox.shrink();
                  return Text(_monthShort[months[i].month - 1], style: theme.textTheme.labelSmall);
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => theme.colorScheme.inverseSurface,
              getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                '${monthTitle(months[group.x])}\n${money(rod.toY.round())}',
                TextStyle(color: theme.colorScheme.onInverseSurface),
              ),
            ),
            touchCallback: (event, resp) {
              if (event is FlTapUpEvent && resp?.spot != null) {
                final m = months[resp!.spot!.touchedBarGroupIndex];
                setState(() {
                  _from = m;
                  _to = m;
                  _preset = 'custom';
                });
              }
            },
          ),
          barGroups: [
            for (var i = 0; i < months.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: totals[i].toDouble(),
                  color: _inRange(months[i])
                      ? palette.first
                      : palette.first.withValues(alpha: 0.4),
                  width: months.length > 12 ? 8 : 14,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                ),
              ]),
          ],
        )),
      ),
    ];
  }

  String _short(int v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 1000) return '${(v / 1000).round()}k';
    return '$v';
  }
}

/// Lista de gastos de la categoría elegida (lee solo el período elegido).
class _DetailList extends StatefulWidget {
  final List<Group> groups;
  final bool mine;
  final DateTime from;
  final DateTime to;
  final bool Function(Category cat, Category fam) matches;
  final String title;
  const _DetailList({
    super.key,
    required this.groups,
    required this.mine,
    required this.from,
    required this.to,
    required this.matches,
    required this.title,
  });
  @override
  State<_DetailList> createState() => _DetailListState();
}

class _DetailListState extends State<_DetailList> {
  late final Future<List<(Expense, Group, int)>> _future = _load();

  Future<List<(Expense, Group, int)>> _load() async {
    final out = <(Expense, Group, int)>[];
    for (final g in widget.groups) {
      final list = await Repo.expensesInRange(g.id, widget.from, widget.to);
      for (final e in list) {
        if (!e.isExpense) continue;
        final cat = categoryById(e.category, g.customCategories);
        if (!widget.matches(cat, familyOf(cat, g.customCategories))) continue;
        final v = widget.mine ? (e.splits[me.uid] ?? 0) : e.amount;
        if (v > 0) out.add((e, g, v));
      }
    }
    out.sort((a, b) => b.$1.date.compareTo(a.$1.date));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<List<(Expense, Group, int)>>(
      future: _future,
      builder: (context, snap) {
        final items = snap.data;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Gastos de ${widget.title}',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          if (snap.hasError)
            Text('No se pudo cargar (¿sin conexión?)', style: theme.textTheme.bodySmall)
          else if (items == null)
            const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()))
          else ...[
            Text('${items.length} gastos en el período', style: theme.textTheme.bodySmall),
            for (final (e, g, v) in items.take(40))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(categoryById(e.category, g.customCategories).icon, size: 20),
                title: Text(e.description, overflow: TextOverflow.ellipsis),
                subtitle: Text('${shortDate(e.date)} · ${g.name}'),
                trailing: Text(money(v), style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            if (items.length > 40)
              Text('... y ${items.length - 40} más', style: theme.textTheme.bodySmall),
          ],
        ]);
      },
    );
  }
}
