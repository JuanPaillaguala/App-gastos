import 'package:material_ui/material_ui.dart';

import '../backup.dart';
import '../data.dart';
import '../format.dart';
import '../logic.dart';
import 'group.dart';
import 'login.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis grupos'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'logout') signOut();
              if (v == 'backup') {
                try {
                  await exportBackup(await Repo.myGroups().first);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('No se pudo exportar: $e')));
                  }
                }
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text(me.email ?? ''),
              ),
              const PopupMenuItem(
                  value: 'backup', child: Text('Exportar respaldo (CSV)')),
              const PopupMenuItem(value: 'logout', child: Text('Cerrar sesión')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createGroup(context),
        icon: const Icon(Icons.group_add),
        label: const Text('Nuevo grupo'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          StreamBuilder<List<Group>>(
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
                      subtitle: Text(
                          'De ${g.info[g.createdBy]?.name ?? 'alguien'}'),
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
          ),
          StreamBuilder<List<Group>>(
            stream: Repo.myGroups(),
            builder: (context, snap) {
              if (snap.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Error al cargar: ${snap.error}'),
                );
              }
              if (!snap.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final groups = snap.data!;
              if (groups.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Aún no tienes grupos.\n\nCrea uno (por ejemplo "Casa") e '
                    'invita a tu pareja con su correo de Google.',
                    textAlign: TextAlign.center,
                  ),
                );
              }
              return Column(children: [for (final g in groups) _GroupTile(g)]);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _createGroup(BuildContext context) async {
    final name = TextEditingController();
    final email = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuevo grupo'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nombre (ej: Casa)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
                labelText: 'Correo a invitar (opcional)',
                helperText: 'El correo de Google de la otra persona'),
          ),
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
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      final e = email.text.trim();
      final id = Repo.createGroup(name.text.trim(), [if (e.contains('@')) e]);
      if (context.mounted) {
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => GroupScreen(groupId: id)));
      }
    }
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
        final net = netBalances((snap.data ?? const []).map((e) => e.raw));
        final mine = net[me.uid] ?? 0;
        final scheme = Theme.of(context).colorScheme;
        final Widget trailing;
        if (!snap.hasData) {
          trailing = const SizedBox.shrink();
        } else if (mine == 0) {
          trailing = const Text('al día');
        } else {
          trailing = Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(mine > 0 ? 'te deben' : 'debes',
                  style: Theme.of(context).textTheme.labelSmall),
              Text(money(mine.abs()),
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: mine > 0 ? Colors.green.shade700 : scheme.error)),
            ],
          );
        }
        return ListTile(
          leading: CircleAvatar(child: Text(g.name.isEmpty ? '?' : g.name[0])),
          title: Text(g.name),
          subtitle: Text(g.members.map((u) => g.nameOf(u)).join(', ')),
          trailing: trailing,
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => GroupScreen(groupId: g.id))),
        );
      },
    );
  }
}
