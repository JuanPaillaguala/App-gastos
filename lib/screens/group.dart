import 'package:material_ui/material_ui.dart';

import '../categories.dart';
import '../data.dart';
import '../format.dart';
import '../group_style.dart';
import '../logic.dart';
import '../stats.dart';
import '../theme.dart';
import 'budget.dart';
import 'charts.dart';
import 'expense_form.dart';
import 'group_settings.dart';
import 'payment.dart';

class GroupScreen extends StatefulWidget {
  final String groupId;
  const GroupScreen({super.key, required this.groupId});
  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> {
  late final Stream<Group> _group = Repo.group(widget.groupId);
  late Stream<List<Expense>> _expenses;
  int _limit = 60;
  bool _maintenanceDone = false;
  // Ocultos al deslizar (hasta que la base de datos confirme el borrado).
  final _hidden = <String>{};

  @override
  void initState() {
    super.initState();
    _expenses = Repo.groupExpenses(widget.groupId, limit: _limit);
  }

  void _more() => setState(() {
        _limit += 100;
        _expenses = Repo.groupExpenses(widget.groupId, limit: _limit);
      });

  /// Una vez por apertura: calcula totales si faltan y crea recurrentes.
  Future<void> _maintenance(Group g) async {
    if (_maintenanceDone) return;
    _maintenanceDone = true;
    try {
      if (g.statsVersion < statsVersion) await Repo.rebuildStats(g.id);
      await Repo.runRecurring(g.id);
    } catch (_) {
      // Sin conexión: se intenta la próxima vez.
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Group>(
      stream: _group,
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
        _maintenance(g);
        return StreamBuilder<List<Expense>>(
          stream: _expenses,
          builder: (context, es) {
            final expenses = (es.data ?? const <Expense>[])
                .where((e) => !_hidden.contains(e.id))
                .toList();
            return Scaffold(
              floatingActionButton: FloatingActionButton.extended(
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ExpenseFormScreen(group: g))),
                icon: const Icon(Icons.post_add),
                label: Text(g.personal ? 'Añadir movimiento' : 'Añadir gasto'),
              ),
              body: CustomScrollView(slivers: [
                _Header(g),
                SliverToBoxAdapter(child: _Summary(g)),
                SliverToBoxAdapter(child: _Actions(g)),
                if (es.hasError)
                  SliverFillRemaining(
                      child: Center(child: Text('Error: ${es.error}')))
                else if (!es.hasData)
                  const SliverFillRemaining(
                      child: Center(child: CircularProgressIndicator()))
                else if (expenses.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                            g.personal
                                ? 'Sin movimientos todavía.\nToca "Añadir movimiento".'
                                : 'Sin gastos todavía.\nToca "Añadir gasto".',
                            textAlign: TextAlign.center),
                      ),
                    ),
                  )
                else ...[
                  _ExpenseSliver(g, expenses, onDismiss: (e) {
                    setState(() => _hidden.add(e.id));
                    Repo.deleteExpense(g.id, e);
                    showUndoDelete(context, g, e, onUndo: () => setState(() => _hidden.remove(e.id)));
                  }),
                  if (expenses.length >= _limit)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: OutlinedButton(
                            onPressed: _more, child: const Text('Ver más antiguos')),
                      ),
                    ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 96)),
              ]),
            );
          },
        );
      },
    );
  }
}

/// Muestra "Se eliminó ... Deshacer".
void showUndoDelete(BuildContext context, Group g, Expense e, {VoidCallback? onUndo}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text('Se eliminó "${e.isPayment ? 'Pago' : e.description}"'),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: 'Deshacer',
        onPressed: () {
          Repo.restoreExpense(g.id, e);
          onUndo?.call();
        },
      ),
    ));
}

/// Encabezado con color del tema y nombre grande del grupo.
class _Header extends StatelessWidget {
  final Group g;
  const _Header(this.g);

  @override
  Widget build(BuildContext context) {
    final scheme = groupScheme(context, g);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final top = dark ? scheme.primaryContainer : scheme.primary;
    final bottom = Color.lerp(top, Colors.black, dark ? 0.35 : 0.25)!;
    final fg = dark ? scheme.onPrimaryContainer : scheme.onPrimary;
    return SliverAppBar(
      pinned: true,
      expandedHeight: 170,
      backgroundColor: top,
      foregroundColor: fg,
      actions: [
        IconButton(
          tooltip: 'Configuración del grupo',
          icon: const Icon(Icons.settings),
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => GroupSettingsScreen(g.id))),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsetsDirectional.only(start: 20, bottom: 16, end: 56),
        title: Text(g.name,
            style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [top, bottom],
            ),
          ),
          child: Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 16, top: 24),
              child: Icon(
                groupIcon(g),
                size: 120,
                color: fg.withValues(alpha: 0.12),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Resumen grande: quién le debe a quién (o gastos del mes si es personal).
class _Summary extends StatelessWidget {
  final Group g;
  const _Summary(this.g);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final big = theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600);
    Widget content;
    if (g.personal) {
      final mk = monthKey(DateTime.now());
      final spent = g.stats.total(mk);
      final inc = g.stats.income(mk).values.fold(0, (a, b) => a + b);
      content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(style: big, children: [
          const TextSpan(text: 'Gastaste '),
          TextSpan(text: money(spent), style: TextStyle(color: negativeColor(context))),
          const TextSpan(text: ' este mes'),
        ])),
        if (inc > 0)
          Text('Ingresos ${money(inc)} · ${inc - spent >= 0 ? 'ahorro' : 'déficit'} ${money((inc - spent).abs())}',
              style: theme.textTheme.bodyMedium),
      ]);
    } else {
      final debts = simplifyDebts(g.balances);
      final mine = debts.where((d) => d.from == me.uid || d.to == me.uid).toList();
      if (debts.isEmpty) {
        content = Text('Están a mano ✨', style: big);
      } else if (mine.isEmpty) {
        content = Text('Tú estás al día', style: big);
      } else {
        content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final d in mine)
            Text.rich(TextSpan(style: big, children: [
              if (d.to == me.uid) ...[
                TextSpan(text: '${g.nameOf(d.from)} te debe '),
                TextSpan(text: money(d.amount), style: TextStyle(color: positiveColor(context))),
              ] else ...[
                TextSpan(text: 'Le debes a ${g.nameOf(d.to)} '),
                TextSpan(text: money(d.amount), style: TextStyle(color: negativeColor(context))),
              ],
            ])),
        ]);
      }
    }
    return Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 8), child: content);
  }
}

/// Botones tipo píldora: Saldar, Gráficos, Saldos / Resumen.
class _Actions extends StatelessWidget {
  final Group g;
  const _Actions(this.g);

  @override
  Widget build(BuildContext context) {
    Widget pill(IconData icon, String label, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: OutlinedButton.icon(
            onPressed: onTap,
            icon: Icon(icon, size: 18),
            label: Text(label),
            style: OutlinedButton.styleFrom(
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
          ),
        );
    void push(Widget w) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Row(children: [
        if (!g.personal)
          pill(Icons.handshake_outlined, 'Saldar', () {
            final debts = simplifyDebts(g.balances);
            final mine = debts.where((d) => d.from == me.uid || d.to == me.uid);
            final d = mine.isNotEmpty ? mine.first : (debts.isNotEmpty ? debts.first : null);
            showPaymentDialog(context, g, from: d?.from, to: d?.to, amount: d?.amount);
          }),
        pill(Icons.savings_outlined, 'Presupuesto', () => push(BudgetScreen(g.id))),
        pill(Icons.pie_chart_outline, 'Gráficos',
            () => push(ChartsScreen(groups: [g], initialScope: g.id))),
        if (g.personal)
          pill(Icons.account_balance_wallet_outlined, 'Resumen',
              () => push(_Page('Resumen', _PersonalSummaryLive(g.id))))
        else
          pill(Icons.balance, 'Saldos',
              () => push(_Page('Saldos', _BalancesLive(g.id)))),
      ]),
    );
  }
}

class _Page extends StatelessWidget {
  final String title;
  final Widget child;
  const _Page(this.title, this.child);
  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: Text(title)), body: child);
}

/// Saldos que se actualizan en vivo (para la página aparte).
class _BalancesLive extends StatelessWidget {
  final String gid;
  const _BalancesLive(this.gid);
  @override
  Widget build(BuildContext context) => StreamBuilder<Group>(
        stream: Repo.group(gid),
        builder: (context, gs) => gs.data == null
            ? const Center(child: CircularProgressIndicator())
            : _Balances(gs.data!),
      );
}

class _PersonalSummaryLive extends StatelessWidget {
  final String gid;
  const _PersonalSummaryLive(this.gid);
  @override
  Widget build(BuildContext context) => StreamBuilder<Group>(
        stream: Repo.group(gid),
        builder: (context, gs) => gs.data == null
            ? const Center(child: CircularProgressIndicator())
            : _PersonalSummary(gs.data!),
      );
}

class _ExpenseSliver extends StatelessWidget {
  final Group g;
  final List<Expense> expenses;
  final void Function(Expense) onDismiss;
  const _ExpenseSliver(this.g, this.expenses, {required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    String? lastMonth;
    for (final e in expenses) {
      final m = monthTitle(e.date);
      if (m != lastMonth) {
        items.add(Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
          child: Text(m,
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
        ));
        lastMonth = m;
      }
      items.add(_ExpenseTile(g, e, onDismiss));
    }
    return SliverList(delegate: SliverChildListDelegate(items));
  }
}

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

class _ExpenseTile extends StatelessWidget {
  final Group g;
  final Expense e;
  final void Function(Expense) onDismiss;
  const _ExpenseTile(this.g, this.e, this.onDismiss);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cat = e.isPayment ? paymentCategory : categoryById(e.category, g.customCategories);
    final iPaid = e.paidBy == me.uid;

    String title = e.description;
    String subtitle;
    String? label;
    String? value;
    Color? color;

    if (e.isPayment) {
      final to = e.splits.keys.first;
      title = '${g.nameOf(e.paidBy)} le pagó a ${g.nameOf(to)}';
      subtitle = 'Pago';
      value = money(e.amount);
    } else if (g.personal) {
      subtitle = cat.name;
      label = e.isIncome ? 'ingreso' : 'gasto';
      value = '${e.isIncome ? '+' : '-'}${money(e.amount)}';
      color = e.isIncome ? positiveColor(context) : null;
    } else {
      subtitle = iPaid
          ? 'Pagaste ${money(e.amount)}'
          : '${g.nameOf(e.paidBy)} pagó ${money(e.amount)}';
      final myShare = e.splits[me.uid] ?? 0;
      final effect = (iPaid ? e.amount : 0) - myShare;
      if (e.isPersonal) {
        label = iPaid ? 'tuyo' : 'de ${g.nameOf(e.paidBy)}';
      } else if (effect > 0) {
        label = 'te deben';
        value = money(effect);
        color = positiveColor(context);
      } else if (effect < 0) {
        label = 'debes';
        value = money(-effect);
        color = negativeColor(context);
      } else {
        label = 'no participas';
      }
    }

    final tile = InkWell(
      onTap: () async {
        if (e.isPayment) {
          showPaymentDetail(context, g, e);
          return;
        }
        final deleted = await Navigator.push<Expense?>(context,
            MaterialPageRoute(builder: (_) => ExpenseFormScreen(group: g, expense: e)));
        if (deleted != null && context.mounted) showUndoDelete(context, g, deleted);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(children: [
          SizedBox(
            width: 34,
            child: Column(children: [
              Text(_months[e.date.month - 1], style: theme.textTheme.labelSmall),
              Text('${e.date.day}', style: theme.textTheme.titleMedium),
            ]),
          ),
          const SizedBox(width: 10),
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: e.isPayment ? scheme.tertiaryContainer : scheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(cat.icon,
                color: e.isPayment ? scheme.onTertiaryContainer : scheme.onPrimaryContainer),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500)),
              Row(children: [
                Flexible(
                  child: Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                ),
                if (e.notes.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.notes, size: 14, color: scheme.onSurfaceVariant),
                ],
                if (e.recurringId != null) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.repeat, size: 14, color: scheme.onSurfaceVariant),
                ],
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (label != null)
              Text(label,
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: color ?? scheme.onSurfaceVariant)),
            if (value != null)
              Text(value,
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(color: color, fontWeight: FontWeight.w600)),
          ]),
        ]),
      ),
    );
    return Dismissible(
      key: ValueKey(e.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: theme.colorScheme.errorContainer,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('Eliminar', style: TextStyle(color: theme.colorScheme.onErrorContainer)),
          const SizedBox(width: 8),
          Icon(Icons.delete_outline, color: theme.colorScheme.onErrorContainer),
        ]),
      ),
      onDismissed: (_) => onDismiss(e),
      child: tile,
    );
  }
}

class _Balances extends StatelessWidget {
  final Group g;
  const _Balances(this.g);

  @override
  Widget build(BuildContext context) {
    final net = g.balances;
    final debts = simplifyDebts(net);
    final theme = Theme.of(context);
    // Total gastado por persona (su parte), excluyendo pagos.
    final spent = <String, int>{
      for (final u in g.members)
        u: g.stats.months.fold(0, (a, mk) => a + g.stats.total(mk, uid: u)),
    };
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
                    ? positiveColor(context)
                    : (net[u] ?? 0) < 0
                        ? negativeColor(context)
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

/// Resumen de finanzas personales: ingresos, gastos y ahorro por mes.
class _PersonalSummary extends StatelessWidget {
  final Group g;
  const _PersonalSummary(this.g);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final months = <DateTime, (int, int)>{
      for (final mk in g.stats.months)
        monthFromKey(mk): (
          g.stats.income(mk).values.fold(0, (a, b) => a + b),
          g.stats.total(mk),
        ),
    }..removeWhere((_, v) => v.$1 == 0 && v.$2 == 0);
    final keys = months.keys.toList()..sort((a, b) => b.compareTo(a));
    if (keys.isEmpty) {
      return const Center(
          child: Text('Agrega ingresos y gastos para ver tu resumen.'));
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Solo tú puedes ver este espacio.', style: theme.textTheme.bodySmall),
      const SizedBox(height: 8),
      for (final k in keys)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(monthTitle(k), style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              _row('Ingresos', months[k]!.$1, const Color(0xFF0E8A63)),
              _row('Gastos', -months[k]!.$2, null),
              const Divider(),
              _row(months[k]!.$1 - months[k]!.$2 >= 0 ? 'Ahorro' : 'Déficit',
                  months[k]!.$1 - months[k]!.$2,
                  months[k]!.$1 - months[k]!.$2 >= 0
                      ? const Color(0xFF0E8A63)
                      : theme.colorScheme.error,
                  bold: true),
            ]),
          ),
        ),
      const SizedBox(height: 96),
    ]);
  }

  Widget _row(String label, int v, Color? color, {bool bold = false}) => Row(
        children: [
          Expanded(child: Text(label)),
          Text('${v < 0 ? '-' : ''}${money(v.abs())}',
              style: TextStyle(
                  color: color,
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
        ],
      );
}
