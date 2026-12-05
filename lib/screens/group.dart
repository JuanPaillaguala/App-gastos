import 'package:material_ui/material_ui.dart';

import '../categories.dart';
import '../data.dart';
import '../format.dart';
import '../logic.dart';
import 'expense_form.dart';
import 'group_settings.dart';
import 'payment.dart';

class GroupScreen extends StatelessWidget {
  final String groupId;
  const GroupScreen({super.key, required this.groupId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Group>(
      stream: Repo.group(groupId),
      builder: (context, gs) {
        final g = gs.data;
        if (g == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
                child: gs.hasError
                    ? Text('No tienes acceso a este grupo.\n${gs.error}')
                    : const CircularProgressIndicator()),
          );
        }
        return StreamBuilder<List<Expense>>(
          stream: Repo.groupExpenses(groupId),
          builder: (context, es) {
            final expenses = es.data ?? const <Expense>[];
            return DefaultTabController(
              length: 2,
              child: Scaffold(
                appBar: AppBar(
                  title: Text(g.name),
                  actions: [
                    IconButton(
                      tooltip: 'Miembros e invitaciones',
                      icon: const Icon(Icons.settings),
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => GroupSettingsScreen(groupId))),
                    ),
                  ],
                  bottom: const TabBar(tabs: [
                    Tab(text: 'Gastos'),
                    Tab(text: 'Saldos'),
                  ]),
                ),
                floatingActionButton: FloatingActionButton.extended(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => ExpenseFormScreen(group: g))),
                  icon: const Icon(Icons.add),
                  label: const Text('Gasto'),
                ),
                body: es.hasError
                    ? Center(child: Text('Error: ${es.error}'))
                    : !es.hasData
                        ? const Center(child: CircularProgressIndicator())
                        : TabBarView(children: [
                            _ExpenseList(g, expenses),
                            _Balances(g, expenses),
                          ]),
              ),
            );
          },
        );
      },
    );
  }
}

class _ExpenseList extends StatelessWidget {
  final Group g;
  final List<Expense> expenses;
  const _ExpenseList(this.g, this.expenses);

  @override
  Widget build(BuildContext context) {
    if (expenses.isEmpty) {
      return const Center(
          child: Padding(
        padding: EdgeInsets.all(32),
        child: Text('Sin gastos todavía.\nToca "+ Gasto" para agregar uno.',
            textAlign: TextAlign.center),
      ));
    }
    final items = <Widget>[];
    String? lastMonth;
    for (final e in expenses) {
      final m = monthTitle(e.date);
      if (m != lastMonth) {
        items.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(m, style: Theme.of(context).textTheme.titleSmall),
        ));
        lastMonth = m;
      }
      items.add(_ExpenseTile(g, e));
    }
    items.add(const SizedBox(height: 96));
    return ListView(children: items);
  }
}

class _ExpenseTile extends StatelessWidget {
  final Group g;
  final Expense e;
  const _ExpenseTile(this.g, this.e);

  @override
  Widget build(BuildContext context) {
    if (e.type == 'payment') {
      final to = e.splits.keys.first;
      return ListTile(
        leading: const CircleAvatar(child: Icon(Icons.payments, size: 20)),
        title: Text('${g.nameOf(e.paidBy)} le pagó a ${g.nameOf(to)}'),
        subtitle: Text(shortDate(e.date)),
        trailing: Text(money(e.amount),
            style: const TextStyle(fontWeight: FontWeight.w600)),
        onTap: () => showPaymentDetail(context, g, e),
      );
    }
    final myShare = e.splits[me.uid] ?? 0;
    final iPaid = e.paidBy == me.uid;
    final myEffect = (iPaid ? e.amount : 0) - myShare;
    final scheme = Theme.of(context).colorScheme;
    String note;
    Color? color;
    if (e.isPersonal) {
      note = 'personal';
    } else if (myEffect > 0) {
      note = 'te deben ${money(myEffect)}';
      color = Colors.green.shade700;
    } else if (myEffect < 0) {
      note = 'debes ${money(-myEffect)}';
      color = scheme.error;
    } else {
      note = 'no participas';
    }
    final cat = categoryById(e.category);
    return ListTile(
      leading: CircleAvatar(child: Icon(cat.icon, size: 20)),
      title: Text(e.description),
      subtitle: Text(
          '${g.nameOf(e.paidBy)} pagó ${money(e.amount)} · ${shortDate(e.date)}'),
      trailing: Text(note,
          style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ExpenseFormScreen(group: g, expense: e))),
    );
  }
}

class _Balances extends StatelessWidget {
  final Group g;
  final List<Expense> expenses;
  const _Balances(this.g, this.expenses);

  @override
  Widget build(BuildContext context) {
    final net = netBalances(expenses.map((e) => e.raw));
    final debts = simplifyDebts(net);
    final theme = Theme.of(context);
    // Total gastado por persona (su parte), excluyendo pagos.
    final spent = <String, int>{};
    for (final e in expenses.where((e) => e.type == 'expense')) {
      e.splits.forEach((u, v) => spent[u] = (spent[u] ?? 0) + v);
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Quién le debe a quién', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      if (debts.isEmpty)
        const Card(
            child: ListTile(
                leading: Icon(Icons.check_circle, color: Colors.green),
                title: Text('Están a mano. Nadie debe nada.'))),
      for (final d in debts)
        Card(
          child: ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: Text('${g.nameOf(d.from)} → ${g.nameOf(d.to)}'),
            subtitle: Text(money(d.amount),
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            trailing: FilledButton.tonal(
              onPressed: () => showPaymentDialog(context, g,
                  from: d.from, to: d.to, amount: d.amount),
              child: const Text('Saldar'),
            ),
          ),
        ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => showPaymentDialog(context, g),
        icon: const Icon(Icons.payments),
        label: const Text('Registrar otro pago'),
      ),
      const SizedBox(height: 24),
      Text('Saldo de cada uno', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      for (final u in {...g.members, ...net.keys})
        ListTile(
          dense: true,
          title: Text(g.nameOf(u)),
          subtitle: Text('Su parte de los gastos: ${money(spent[u] ?? 0)}'),
          trailing: Text(
            (net[u] ?? 0) == 0
                ? 'al día'
                : (net[u]! > 0
                    ? '+${money(net[u]!)}'
                    : '-${money(-net[u]!)}'),
            style: TextStyle(
                color: (net[u] ?? 0) > 0
                    ? Colors.green.shade700
                    : (net[u] ?? 0) < 0
                        ? theme.colorScheme.error
                        : null,
                fontWeight: FontWeight.bold),
          ),
        ),
      const SizedBox(height: 8),
      Text(
        'Positivo = le deben. Negativo = debe. '
        '"Saldar" registra un pago por el monto total; puedes cambiarlo si fue un abono.',
        style: theme.textTheme.bodySmall,
      ),
    ]);
  }
}
