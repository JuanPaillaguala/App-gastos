import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../bank.dart';
import '../data.dart';
import '../format.dart';
import '../group_style.dart';
import 'expense_form.dart';

/// Ajuste "Leer avisos del banco": activar la opción y dar el permiso.
class BankSettingsScreen extends StatefulWidget {
  const BankSettingsScreen({super.key});
  @override
  State<BankSettingsScreen> createState() => _BankSettingsScreenState();
}

class _BankSettingsScreenState extends State<BankSettingsScreen>
    with WidgetsBindingObserver {
  BankStatus? _s;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Al volver de los Ajustes de Android, se revisa si dio el permiso.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    try {
      final s = await Bank.status();
      if (mounted) setState(() => _s = s);
    } catch (_) {}
  }

  Future<void> _toggle(bool on) async {
    await Bank.setEnabled(on);
    await _load();
    if (on && _s != null && !_s!.access) await Bank.openAccessSettings();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = _s;
    return Scaffold(
      appBar: AppBar(title: const Text('Leer avisos del banco')),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.only(bottom: 32), children: [
              SwitchListTile(
                secondary: const Icon(Icons.credit_card),
                title: const Text('Leer avisos de compra de CMR'),
                subtitle: Text(s.working
                    ? 'Activado: cada compra con tu CMR queda como gasto pendiente'
                    : s.enabled
                        ? 'Falta dar el permiso (abajo)'
                        : 'Apagado'),
                value: s.enabled,
                onChanged: _toggle,
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Text(
                  'Cuando llega un aviso "Compraste \$X en COMERCIO" de CMR Falabella, la app '
                  'lo lee en este teléfono, saca el monto y el comercio, y lo deja como '
                  'gasto pendiente. Tú eliges el grupo, la división y la categoría antes de '
                  'guardarlo. El resto de tus notificaciones se ignora y nada se envía a '
                  'ningún lado.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              if (s.enabled) ...[
                _Step(
                  done: s.access,
                  title: s.access
                      ? 'Acceso a notificaciones concedido'
                      : 'Dar "Acceso a notificaciones"',
                  body: s.access
                      ? 'Puedes quitarlo cuando quieras en los Ajustes del teléfono.'
                      : 'Abre la pantalla de Android y activa el interruptor de "App Gastos".',
                  action: s.access ? null : 'Abrir ajustes',
                  onAction: Bank.openAccessSettings,
                ),
                if (!s.access && s.sdk >= 33)
                  _Step(
                    done: false,
                    title: '¿Sale "Ajuste restringido" o no deja activarlo?',
                    body: 'Android bloquea este permiso en apps instaladas desde un archivo. '
                        'Toca "Abrir info de la app", luego el menú ⋮ (arriba a la derecha) y '
                        '"Permitir ajustes restringidos". Después vuelve a "Abrir ajustes".',
                    action: 'Abrir info de la app',
                    onAction: Bank.openAppSettings,
                  ),
                _Step(
                  done: s.canNotify,
                  title: s.canNotify
                      ? 'Notificaciones de la app permitidas'
                      : 'Permitir notificaciones de la app',
                  body: s.canNotify
                      ? 'Te avisará "Nuevo gasto pendiente" con cada compra.'
                      : 'Para que te avise "Nuevo gasto pendiente". Sin esto igual quedan en '
                          'la bandeja de pendientes.',
                  action: s.canNotify ? null : 'Permitir',
                  onAction: () async {
                    await Bank.requestNotify();
                    await Future.delayed(const Duration(seconds: 2));
                    await _load();
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.science_outlined),
                  title: const Text('Probar con un aviso de ejemplo'),
                  subtitle: const Text(r'Crea un pendiente de $4.180 para ver cómo funciona'),
                  onTap: () async {
                    final ok = await Bank.test();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(ok
                            ? 'Listo: revisa la notificación o la bandeja de pendientes'
                            : 'Ya existe un ejemplo reciente en pendientes')));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.inbox_outlined),
                  title: const Text('Ver gastos pendientes'),
                  trailing: ValueListenableBuilder(
                    valueListenable: Bank.pending,
                    builder: (context, items, _) => items.isEmpty
                        ? const SizedBox.shrink()
                        : Badge(label: Text('${items.length}')),
                  ),
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const BankPendingScreen())),
                ),
              ],
            ]),
    );
  }
}

class _Step extends StatelessWidget {
  final bool done;
  final String title;
  final String body;
  final String? action;
  final VoidCallback onAction;
  const _Step(
      {required this.done,
      required this.title,
      required this.body,
      required this.action,
      required this.onAction});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
          color: done ? scheme.primary : scheme.outline),
      title: Text(title),
      subtitle: Text(body),
      isThreeLine: true,
      trailing: action == null
          ? null
          : FilledButton.tonal(onPressed: onAction, child: Text(action!)),
    );
  }
}

/// Bandeja de gastos pendientes leídos de los avisos del banco.
class BankPendingScreen extends StatefulWidget {
  const BankPendingScreen({super.key});
  @override
  State<BankPendingScreen> createState() => _BankPendingScreenState();
}

class _BankPendingScreenState extends State<BankPendingScreen> {
  late final Stream<List<Group>> _groups = Repo.myGroups();

  @override
  void initState() {
    super.initState();
    Bank.refresh();
  }

  Future<void> _confirm(BankItem item, List<Group> groups) async {
    if (groups.isEmpty) return;
    final g = groups.length == 1
        ? groups.first
        : await showModalBottomSheet<Group>(
            context: context,
            showDragHandle: true,
            isScrollControlled: true,
            builder: (ctx) => SafeArea(
              child: ListView(shrinkWrap: true, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text('¿En qué grupo va ${money(item.amount)} en ${item.merchant}?',
                      style: Theme.of(ctx).textTheme.titleMedium),
                ),
                for (final g in groups)
                  ListTile(
                    leading: CircleAvatar(child: Icon(groupIcon(g), size: 20)),
                    title: Text(g.name),
                    subtitle: Text(g.personal ? 'Personal · solo tú' : 'Compartido'),
                    onTap: () => Navigator.pop(ctx, g),
                  ),
              ]),
            ),
          );
    if (g == null || !mounted) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseFormScreen(
          group: g,
          prefill: ExpensePrefill(
              description: item.merchant,
              amount: item.amount,
              date: item.postedAt,
              notes: item.note),
        ),
      ),
    );
    if (saved == true) {
      await Bank.confirmed(item);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gasto guardado en "${g.name}"')));
      }
    }
  }

  Future<void> _discard(BankItem item) async {
    await Bank.discard(item);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Descartado: ${item.merchant}'),
      action: SnackBarAction(label: 'Deshacer', onPressed: () => Bank.restore(item)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fmt = DateFormat("EEE d MMM, HH:mm", 'es');
    return Scaffold(
      appBar: AppBar(title: const Text('Gastos pendientes')),
      body: StreamBuilder<List<Group>>(
        stream: _groups,
        builder: (context, gs) => ValueListenableBuilder<List<BankItem>>(
          valueListenable: Bank.pending,
          builder: (context, items, _) {
            if (items.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('No hay gastos pendientes.\n\nCuando compres con tu CMR, '
                      'el aviso del banco aparecerá aquí para confirmarlo.',
                      textAlign: TextAlign.center),
                ),
              );
            }
            final groups = gs.data ?? const <Group>[];
            return ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text('Confirma cada compra eligiendo el grupo, o descártala '
                      'si no corresponde (por ejemplo, si ya la anotaste).',
                      style: theme.textTheme.bodySmall),
                ),
                for (final i in items)
                  Dismissible(
                    key: ValueKey(i.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 24),
                      color: theme.colorScheme.errorContainer,
                      child: const Icon(Icons.delete_outline),
                    ),
                    onDismissed: (_) => _discard(i),
                    child: Card(
                      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(
                              child: Text(i.merchant,
                                  style: theme.textTheme.titleMedium,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis),
                            ),
                            Text(money(i.amount),
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold)),
                            const SizedBox(width: 8),
                          ]),
                          const SizedBox(height: 2),
                          Text(
                              '${fmt.format(i.postedAt)}'
                              '${i.card.isEmpty ? '' : ' · CMR terminada en ${i.card}'}',
                              style: theme.textTheme.bodySmall),
                          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                            TextButton(
                                onPressed: () => _discard(i), child: const Text('Descartar')),
                            const SizedBox(width: 4),
                            FilledButton.icon(
                              onPressed: groups.isEmpty ? null : () => _confirm(i, groups),
                              icon: const Icon(Icons.check),
                              label: const Text('Confirmar'),
                            ),
                          ]),
                        ]),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
