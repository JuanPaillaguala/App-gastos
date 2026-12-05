import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../categories.dart';
import '../data.dart';
import '../format.dart';
import '../theme.dart';

/// Presupuesto mensual por familia de categorías: cuánto llevas y cuánto queda.
class BudgetScreen extends StatefulWidget {
  final String groupId;
  const BudgetScreen(this.groupId, {super.key});
  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Group>(
      stream: Repo.group(widget.groupId),
      builder: (context, gs) => StreamBuilder<List<Expense>>(
        stream: Repo.groupExpenses(widget.groupId),
        builder: (context, es) {
          final g = gs.data;
          final list = es.data;
          return Scaffold(
            appBar: AppBar(title: const Text('Presupuesto mensual')),
            body: g == null || list == null
                ? const Center(child: CircularProgressIndicator())
                : _body(context, g, list),
          );
        },
      ),
    );
  }

  Widget _body(BuildContext context, Group g, List<Expense> list) {
    final theme = Theme.of(context);
    final extra = g.customCategories;
    // Gastado por familia en el mes (total del grupo).
    final spent = <String, int>{};
    for (final e in list) {
      if (!e.isExpense || e.date.year != _month.year || e.date.month != _month.month) {
        continue;
      }
      final fam = familyOf(categoryById(e.category, extra), extra);
      spent[fam.id] = (spent[fam.id] ?? 0) + e.amount;
    }
    final fams = allExpenseCategories(extra).where((c) => c.parent == null).toList();
    final withBudget = fams.where((f) => (g.budgets[f.id] ?? 0) > 0).toList();
    final without = fams.where((f) => (g.budgets[f.id] ?? 0) <= 0).toList()
      ..sort((a, b) => (spent[b.id] ?? 0).compareTo(spent[a.id] ?? 0));
    final totalBudget = withBudget.fold(0, (a, f) => a + g.budgets[f.id]!);
    final totalSpentBudgeted = withBudget.fold(0, (a, f) => a + (spent[f.id] ?? 0));
    final now = DateTime.now();
    final isCurrent = _month.year == now.year && _month.month == now.month;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final daysLeft = isCurrent ? daysInMonth - now.day + 1 : 0;

    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        IconButton(
            tooltip: 'Mes anterior',
            onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
            icon: const Icon(Icons.chevron_left)),
        Expanded(
            child: Text(monthTitle(_month),
                textAlign: TextAlign.center, style: theme.textTheme.titleMedium)),
        IconButton(
            tooltip: 'Mes siguiente',
            onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
            icon: const Icon(Icons.chevron_right)),
      ]),
      if (g.personal)
        Text('Cuenta tus gastos de este espacio personal.', style: theme.textTheme.bodySmall)
      else
        Text('Cuenta el total de gastos del grupo (de ambos).', style: theme.textTheme.bodySmall),
      const SizedBox(height: 12),
      if (withBudget.isNotEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Total presupuestado', style: theme.textTheme.labelLarge),
              const SizedBox(height: 4),
              _Bar(spent: totalSpentBudgeted, budget: totalBudget, big: true),
              if (isCurrent && totalBudget - totalSpentBudgeted > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                      'Quedan $daysLeft días: puedes gastar ~${money((totalBudget - totalSpentBudgeted) ~/ daysLeft)} por día.',
                      style: theme.textTheme.bodySmall),
                ),
            ]),
          ),
        ),
      const SizedBox(height: 8),
      for (final f in withBudget)
        Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _edit(context, g, f),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(f.icon, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(f.name, style: theme.textTheme.titleSmall)),
                  const Icon(Icons.edit, size: 16),
                ]),
                const SizedBox(height: 8),
                _Bar(spent: spent[f.id] ?? 0, budget: g.budgets[f.id]!),
              ]),
            ),
          ),
        ),
      const SizedBox(height: 16),
      Text(withBudget.isEmpty ? 'Toca una familia para ponerle presupuesto' : 'Sin presupuesto',
          style: theme.textTheme.titleSmall),
      for (final f in without)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(f.icon),
          title: Text(f.name),
          subtitle: Text('Gastado este mes: ${money(spent[f.id] ?? 0)}'),
          trailing: const Icon(Icons.add),
          onTap: () => _edit(context, g, f),
        ),
    ]);
  }

  Future<void> _edit(BuildContext context, Group g, Category f) async {
    final c = TextEditingController(
        text: (g.budgets[f.id] ?? 0) > 0 ? thousands(g.budgets[f.id]!) : '');
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Presupuesto: ${f.name}'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
              labelText: 'Monto por mes', prefixText: '\$ ',
              helperText: 'Se repite todos los meses'),
        ),
        actions: [
          if ((g.budgets[f.id] ?? 0) > 0)
            TextButton(onPressed: () => Navigator.pop(ctx, 'del'), child: const Text('Quitar')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'ok'), child: const Text('Guardar')),
        ],
      ),
    );
    if (r == 'del') Repo.setBudget(g.id, f.id, null);
    if (r == 'ok') Repo.setBudget(g.id, f.id, parseMoney(c.text));
  }
}

/// Barra de avance con texto "Quedan $X" / "Te pasaste por $X".
class _Bar extends StatelessWidget {
  final int spent;
  final int budget;
  final bool big;
  const _Bar({required this.spent, required this.budget, this.big = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = budget == 0 ? 0.0 : spent / budget;
    final over = spent > budget;
    final warn = !over && ratio >= 0.8;
    final color = over
        ? negativeColor(context)
        : warn
            ? const Color(0xFFE0A100)
            : theme.colorScheme.primary;
    final left = budget - spent;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
          child: Text('${money(spent)} de ${money(budget)}',
              style: big ? theme.textTheme.titleLarge : theme.textTheme.bodyMedium),
        ),
        Text('${(ratio * 100).round()}%', style: theme.textTheme.labelLarge),
      ]),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: ratio.clamp(0, 1).toDouble(),
          minHeight: big ? 12 : 8,
          color: color,
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
        ),
      ),
      const SizedBox(height: 6),
      Row(children: [
        Icon(
            over
                ? Icons.error_outline
                : warn
                    ? Icons.warning_amber
                    : Icons.check_circle_outline,
            size: 16,
            color: color),
        const SizedBox(width: 4),
        Text(
          over ? 'Te pasaste por ${money(-left)}' : 'Te quedan ${money(left)}',
          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ]),
    ]);
  }
}
