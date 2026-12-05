import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../categories.dart';
import '../data.dart';
import '../format.dart';

/// Paleta categórica validada (claro / oscuro), en orden fijo.
const _light = [
  Color(0xFF257DE0), Color(0xFFF47230), Color(0xFF00B894), Color(0xFFF2A600),
  Color(0xFFEE7FAC), Color(0xFF008A17), Color(0xFF6A4CE2), Color(0xFF9E9E9E),
];
const _dark = [
  Color(0xFF338CED), Color(0xFFE76624), Color(0xFF00A888), Color(0xFFD28E05),
  Color(0xFFE24D8B), Color(0xFF0AAC23), Color(0xFF9887EF), Color(0xFF8A8A8A),
];

/// Un gasto ya reducido a lo que se grafica.
class _Item {
  final DateTime month;
  final Category cat;
  final int amount;
  final bool income;
  _Item(this.month, this.cat, this.amount, this.income);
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
  bool _year = false;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  Map<String, List<Expense>>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.initialScope != null) _scope = widget.initialScope!;
    _load();
  }

  Future<void> _load() async {
    try {
      final out = <String, List<Expense>>{};
      for (final g in widget.groups) {
        out[g.id] = await Repo.allExpenses(g.id);
      }
      if (mounted) setState(() => _data = out);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  List<_Item> _items() {
    final out = <_Item>[];
    for (final g in widget.groups) {
      if (_scope != _mine && _scope != g.id) continue;
      for (final e in _data![g.id] ?? const <Expense>[]) {
        if (e.isPayment) continue;
        final m = DateTime(e.date.year, e.date.month);
        final cat = categoryById(e.category, g.customCategories);
        if (e.isIncome) {
          out.add(_Item(m, cat, e.amount, true));
          continue;
        }
        // "Mis gastos": solo mi parte. Un grupo: el total del gasto.
        final v = _scope == _mine ? (e.splits[me.uid] ?? 0) : e.amount;
        if (v > 0) out.add(_Item(m, cat, v, false));
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Gráficos')),
      body: _error != null
          ? Center(child: Text('Error: $_error'))
          : _data == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _filters(theme),
                      const SizedBox(height: 16),
                      ..._year ? _yearView(theme) : _monthView(theme),
                    ],
                  ),
                ),
    );
  }

  Widget _filters(ThemeData theme) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DropdownButtonFormField<String>(
        initialValue: _scope,
        isExpanded: true,
        decoration: const InputDecoration(
            labelText: 'Qué mirar', border: OutlineInputBorder(), isDense: true),
        items: [
          const DropdownMenuItem(
              value: _mine, child: Text('Mis gastos (mi parte de todo)')),
          for (final g in widget.groups)
            DropdownMenuItem(
                value: g.id,
                child: Text(g.personal ? '${g.name} (personal)' : '${g.name} (total del grupo)')),
        ],
        onChanged: (v) => setState(() => _scope = v!),
      ),
      const SizedBox(height: 12),
      Row(children: [
        IconButton(
          tooltip: 'Anterior',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
        ),
        Expanded(
          child: Text(
            _year ? '12 meses hasta ${monthTitle(_month)}' : monthTitle(_month),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
        IconButton(
          tooltip: 'Siguiente',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
        ),
      ]),
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Mes')),
          ButtonSegment(value: true, label: Text('12 meses')),
        ],
        selected: {_year},
        onSelectionChanged: (v) => setState(() => _year = v.first),
      ),
    ]);
  }

  // ---------- Vista mensual ----------

  List<Widget> _monthView(ThemeData theme) {
    final items = _items();
    final cur = items.where((i) => i.month == _month);
    final prevMonth = DateTime(_month.year, _month.month - 1);
    final total = cur.where((i) => !i.income).fold(0, (a, i) => a + i.amount);
    final prev = items
        .where((i) => i.month == prevMonth && !i.income)
        .fold(0, (a, i) => a + i.amount);
    final income = cur.where((i) => i.income).fold(0, (a, i) => a + i.amount);
    final byCat = _byCategory(cur.where((i) => !i.income));
    return [
      _hero(theme, 'Gastos del mes', total, prev: prev, prevLabel: monthTitle(prevMonth)),
      if (income > 0) ...[
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _mini(theme, 'Ingresos', income)),
          const SizedBox(width: 8),
          Expanded(child: _mini(theme, income - total >= 0 ? 'Ahorro' : 'Déficit', income - total)),
        ]),
      ],
      const SizedBox(height: 24),
      Text('Por categoría', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      if (byCat.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text('Sin gastos este mes.', textAlign: TextAlign.center),
        )
      else
        ..._categoryBlock(theme, byCat, total),
    ];
  }

  // ---------- Vista 12 meses ----------

  List<Widget> _yearView(ThemeData theme) {
    final items = _items();
    final months = [
      for (var k = 11; k >= 0; k--) DateTime(_month.year, _month.month - k)
    ];
    final totals = [
      for (final m in months)
        items.where((i) => i.month == m && !i.income).fold(0, (a, i) => a + i.amount)
    ];
    final sum = totals.fold(0, (a, b) => a + b);
    final withData = totals.where((t) => t > 0).length;
    final avg = withData == 0 ? 0 : sum ~/ withData;
    final inRange = items.where((i) => !i.income && months.contains(i.month));
    final byCat = _byCategory(inRange);
    final dark = theme.brightness == Brightness.dark;
    final color = (dark ? _dark : _light).first;
    final maxY = totals.fold(0, (a, b) => a > b ? a : b).toDouble();
    return [
      _hero(theme, 'Total 12 meses', sum),
      const SizedBox(height: 8),
      _mini(theme, 'Promedio mensual (meses con gastos)', avg),
      const SizedBox(height: 24),
      Text('Gastos por mes', style: theme.textTheme.titleMedium),
      Text('Toca una barra para ver ese mes', style: theme.textTheme.bodySmall),
      const SizedBox(height: 12),
      SizedBox(
        height: 220,
        child: BarChart(
          BarChartData(
            maxY: maxY == 0 ? 1 : maxY * 1.1,
            gridData: FlGridData(
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) => FlLine(
                  color: theme.dividerColor.withValues(alpha: 0.4), strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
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
                    final m = months[v.toInt()];
                    const names = ['E', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];
                    return Text(names[m.month - 1], style: theme.textTheme.labelSmall);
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
                  setState(() {
                    _month = months[resp!.spot!.touchedBarGroupIndex];
                    _year = false;
                  });
                }
              },
            ),
            barGroups: [
              for (var i = 0; i < 12; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: totals[i].toDouble(),
                    color: color,
                    width: 14,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                  ),
                ]),
            ],
          ),
        ),
      ),
      const SizedBox(height: 24),
      Text('Por categoría (12 meses)', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      if (byCat.isEmpty)
        const Text('Sin gastos en este período.')
      else
        ..._categoryBlock(theme, byCat, sum),
    ];
  }

  // ---------- Piezas ----------

  List<MapEntry<Category, int>> _byCategory(Iterable<_Item> items) {
    final m = <String, (Category, int)>{};
    for (final i in items) {
      final (c, v) = m[i.cat.id] ?? (i.cat, 0);
      m[i.cat.id] = (c, v + i.amount);
    }
    final list = m.values.map((e) => MapEntry(e.$1, e.$2)).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  List<Widget> _categoryBlock(
      ThemeData theme, List<MapEntry<Category, int>> byCat, int total) {
    final palette = theme.brightness == Brightness.dark ? _dark : _light;
    // Máximo 7 categorías con color propio; el resto se agrupa en "Otras".
    final top = byCat.take(7).toList();
    final rest = byCat.skip(7).fold(0, (a, e) => a + e.value);
    final slices = <(String, IconData, int, Color)>[
      for (var i = 0; i < top.length; i++)
        (top[i].key.name, top[i].key.icon, top[i].value, palette[i]),
      if (rest > 0) ('Otras categorías', Icons.more_horiz, rest, palette[7]),
    ];
    return [
      SizedBox(
        height: 200,
        child: PieChart(PieChartData(
          sectionsSpace: 2,
          centerSpaceRadius: 56,
          sections: [
            for (final s in slices)
              PieChartSectionData(
                  value: s.$3.toDouble(), color: s.$4, radius: 36, showTitle: false),
          ],
        )),
      ),
      const SizedBox(height: 12),
      for (final s in slices)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: s.$4, borderRadius: BorderRadius.circular(3)),
          ),
          title: Row(children: [
            Icon(s.$2, size: 16),
            const SizedBox(width: 6),
            Expanded(child: Text(s.$1, overflow: TextOverflow.ellipsis)),
          ]),
          trailing: Text(
            '${money(s.$3)}  ${total == 0 ? 0 : (s.$3 * 100 / total).round()}%',
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      if (rest > 0) ...[
        const SizedBox(height: 8),
        Text('Detalle de "Otras categorías":', style: theme.textTheme.bodySmall),
        for (final e in byCat.skip(7))
          Text('  ${e.key.name}: ${money(e.value)}', style: theme.textTheme.bodySmall),
      ],
    ];
  }

  Widget _hero(ThemeData theme, String label, int value, {int? prev, String? prevLabel}) {
    String? delta;
    if (prev != null && prev > 0) {
      final pct = ((value - prev) * 100 / prev).round();
      delta = '${pct >= 0 ? '▲' : '▼'} ${pct.abs()}% vs $prevLabel (${money(prev)})';
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: theme.textTheme.labelLarge),
          Text(money(value), style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
          if (delta != null) Text(delta, style: theme.textTheme.bodySmall),
        ]),
      ),
    );
  }

  Widget _mini(ThemeData theme, String label, int value) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: theme.textTheme.labelMedium),
            Text('${value < 0 ? '-' : ''}${money(value.abs())}',
                style: theme.textTheme.titleLarge),
          ]),
        ),
      );

  String _short(int v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 1000) return '${(v / 1000).round()}k';
    return '$v';
  }
}
