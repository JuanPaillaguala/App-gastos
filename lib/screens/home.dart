import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../excel_io.dart';
import '../format.dart';
import '../logic.dart';
import '../theme.dart';
import 'charts.dart';
import 'group.dart';
import 'login.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _maybeAskTheme();
  }

  /// La primera vez, cada persona elige su color.
  Future<void> _maybeAskTheme() async {
    try {
      final d = await FirebaseFirestore.instance.collection('users').doc(me.uid).get();
      if (d.data()?['theme'] == null && mounted) {
        await Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AppearanceScreen(firstTime: true)));
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Group>>(
      stream: Repo.myGroups(),
      builder: (context, snap) {
        final groups = snap.data;
        final pages = [
          _GroupsTab(groups: groups, error: snap.error),
          groups == null
              ? const Center(child: CircularProgressIndicator())
              : ChartsScreen(key: ValueKey(groups.length), groups: groups),
          _AccountTab(groups: groups),
        ];
        return Scaffold(
          body: IndexedStack(index: _tab, children: pages),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Grupos'),
              NavigationDestination(icon: Icon(Icons.pie_chart_outline), selectedIcon: Icon(Icons.pie_chart), label: 'Gráficos'),
              NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Cuenta'),
            ],
          ),
        );
      },
    );
  }
}

class _AccountTab extends StatelessWidget {
  final List<Group>? groups;
  const _AccountTab({required this.groups});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Cuenta')),
      body: ListView(children: [
        ListTile(
          leading: CircleAvatar(
            radius: 24,
            backgroundImage: me.photoURL == null ? null : NetworkImage(me.photoURL!),
            child: me.photoURL == null ? const Icon(Icons.person) : null,
          ),
          title: Text(me.displayName ?? '', style: theme.textTheme.titleMedium),
          subtitle: Text(me.email ?? ''),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: const Text('Apariencia'),
          subtitle: const Text('Color de la app y modo claro u oscuro'),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AppearanceScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.save_alt),
          title: const Text('Descargar todo en Excel'),
          subtitle: const Text('Respaldo de todos tus grupos'),
          onTap: groups == null
              ? null
              : () async {
                  try {
                    await shareExport(groups!);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('No se pudo exportar: $e')));
                    }
                  }
                },
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Cerrar sesión'),
          onTap: signOut,
        ),
      ]),
    );
  }
}

class _GroupsTab extends StatelessWidget {
  final List<Group>? groups;
  final Object? error;
  const _GroupsTab({required this.groups, this.error});

  @override
  Widget build(BuildContext context) {
    final groups = this.groups;
    return Scaffold(
      appBar: AppBar(
        title: Text('Hola, ${(me.displayName ?? '').split(' ').first}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createGroup(context),
        icon: const Icon(Icons.group_add),
        label: const Text('Nuevo grupo'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          const _Invites(),
          if (error != null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Error al cargar: $error'),
            )
          else if (groups == null)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            ..._sections(context, groups),
        ],
      ),
    );
  }

  List<Widget> _sections(BuildContext context, List<Group> groups) {
    final theme = Theme.of(context);
    final personal = groups.where((g) => g.personal).toList();
    final shared = groups.where((g) => !g.personal).toList();
    Widget header(String t, String sub) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: theme.textTheme.titleSmall),
            Text(sub, style: theme.textTheme.bodySmall),
          ]),
        );
    return [
      header('Personal', 'Solo tú lo ves'),
      if (personal.isEmpty)
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.lock_outline)),
          title: const Text('Crear "Mis finanzas"'),
          subtitle: const Text('Lleva tus ingresos y gastos personales'),
          onTap: () {
            final id = Repo.createPersonal();
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => GroupScreen(groupId: id)));
          },
        ),
      for (final g in personal) _GroupTile(g),
      header('Compartidos', 'Visibles para los miembros de cada grupo'),
      if (shared.isEmpty)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Aún no tienes grupos compartidos. Crea uno (por ejemplo '
              '"Casa") e invita a tu pareja con su correo de Google.'),
        ),
      for (final g in shared) _GroupTile(g),
    ];
  }

  Future<void> _createGroup(BuildContext context) async {
    final name = TextEditingController();
    final email = TextEditingController();
    var personal = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Nuevo grupo'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Compartido'), icon: Icon(Icons.group)),
                ButtonSegment(value: true, label: Text('Personal'), icon: Icon(Icons.lock_outline)),
              ],
              selected: {personal},
              onSelectionChanged: (v) => setState(() => personal = v.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                  labelText: personal ? 'Nombre (ej: Mis finanzas)' : 'Nombre (ej: Casa)'),
            ),
            if (!personal) ...[
              const SizedBox(height: 12),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                    labelText: 'Correo a invitar (opcional)',
                    helperText: 'El correo de Google de la otra persona'),
              ),
            ] else ...[
              const SizedBox(height: 12),
              const Text('Solo tú vas a ver este grupo. Puedes anotar ingresos y gastos.'),
            ],
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Crear')),
          ],
        ),
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      final e = email.text.trim();
      final id = personal
          ? Repo.createPersonal(name: name.text.trim())
          : Repo.createGroup(name.text.trim(), [if (e.contains('@')) e]);
      if (context.mounted) {
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => GroupScreen(groupId: id)));
      }
    }
  }
}

class _Invites extends StatelessWidget {
  const _Invites();
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Group>>(
      stream: Repo.myInvites(),
      builder: (context, snap) {
        final inv = snap.data ?? const [];
        return Column(children: [
          for (final g in inv)
            Card(
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: ListTile(
                leading: const Icon(Icons.mail),
                title: Text('Invitación a "${g.name}"'),
                subtitle: Text('De ${g.info[g.createdBy]?.name ?? 'alguien'}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                      tooltip: 'Rechazar',
                      onPressed: () => Repo.declineInvite(g),
                      icon: const Icon(Icons.close)),
                  FilledButton(
                      onPressed: () => Repo.acceptInvite(g),
                      child: const Text('Unirme')),
                ]),
              ),
            ),
        ]);
      },
    );
  }
}

class _GroupTile extends StatelessWidget {
  final Group g;
  const _GroupTile(this.g);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Expense>>(
      stream: Repo.groupExpenses(g.id),
      builder: (context, snap) {
        final scheme = Theme.of(context).colorScheme;
        final list = snap.data ?? const <Expense>[];
        Widget trailing = const SizedBox.shrink();
        String subtitle;
        if (g.personal) {
          final now = DateTime.now();
          final month = list.where(
              (e) => e.date.year == now.year && e.date.month == now.month);
          final spent = month.where((e) => e.isExpense).fold(0, (a, e) => a + e.amount);
          subtitle = 'Personal · solo tú';
          if (snap.hasData) {
            trailing = Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('gastos del mes', style: Theme.of(context).textTheme.labelSmall),
                Text(money(spent), style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            );
          }
        } else {
          subtitle = g.members.map((u) => g.nameOf(u)).join(', ');
          final mine = netBalances(list.map((e) => e.raw))[me.uid] ?? 0;
          if (snap.hasData) {
            trailing = mine == 0
                ? const Text('al día')
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(mine > 0 ? 'te deben' : 'debes',
                          style: Theme.of(context).textTheme.labelSmall),
                      Text(money(mine.abs()),
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: mine > 0 ? positiveColor(context) : negativeColor(context))),
                    ],
                  );
          }
        }
        return ListTile(
          leading: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: g.personal ? scheme.secondaryContainer : scheme.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: g.personal
                ? Icon(Icons.lock_outline, color: scheme.onSecondaryContainer)
                : Text(g.name.isEmpty ? '?' : g.name[0].toUpperCase(),
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: scheme.onPrimaryContainer)),
          ),
          title: Text(g.name),
          subtitle: Text(subtitle),
          trailing: trailing,
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => GroupScreen(groupId: g.id))),
        );
      },
    );
  }
}
