import 'package:material_ui/material_ui.dart';

import '../backup.dart';
import '../data.dart';
import 'import_splitwise.dart';

class GroupSettingsScreen extends StatelessWidget {
  final String groupId;
  const GroupSettingsScreen(this.groupId, {super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Group>(
      stream: Repo.group(groupId),
      builder: (context, snap) {
        final g = snap.data;
        if (g == null) {
          return Scaffold(
              appBar: AppBar(),
              body: const Center(child: CircularProgressIndicator()));
        }
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(title: const Text('Grupo')),
          body: ListView(children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: Text(g.name),
              subtitle: const Text('Cambiar nombre'),
              onTap: () => _rename(context, g),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text('Miembros', style: theme.textTheme.titleSmall),
            ),
            for (final u in g.members)
              ListTile(
                leading: const Icon(Icons.person),
                title: Text(g.info[u]?.name ?? u),
                subtitle: Text(g.info[u]?.email ?? ''),
              ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text('Invitaciones pendientes',
                  style: theme.textTheme.titleSmall),
            ),
            if (g.invites.isEmpty)
              const ListTile(title: Text('Ninguna')),
            for (final e in g.invites)
              ListTile(
                leading: const Icon(Icons.mail_outline),
                title: Text(e),
                subtitle: const Text('Verá la invitación al entrar a la app'),
                trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Repo.removeInvite(g.id, e)),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.tonalIcon(
                onPressed: () => _invite(context, g),
                icon: const Icon(Icons.person_add),
                label: const Text('Invitar por correo'),
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text('Datos', style: theme.textTheme.titleSmall),
            ),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('Importar desde Splitwise'),
              subtitle: const Text('Archivo CSV exportado de un grupo'),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ImportSplitwiseScreen(group: g))),
            ),
            ListTile(
              leading: const Icon(Icons.save_alt),
              title: const Text('Exportar respaldo de este grupo'),
              subtitle: const Text('CSV para guardar en Drive, correo, etc.'),
              onTap: () => _export(context, [g]),
            ),
            const SizedBox(height: 24),
          ]),
        );
      },
    );
  }

  Future<void> _export(BuildContext context, List<Group> groups) async {
    try {
      await exportBackup(groups);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo exportar: $e')));
      }
    }
  }

  Future<void> _rename(BuildContext context, Group g) async {
    final c = TextEditingController(text: g.name);
    final ok = await _ask(context, 'Nombre del grupo', c);
    if (ok && c.text.trim().isNotEmpty) Repo.renameGroup(g.id, c.text.trim());
  }

  Future<void> _invite(BuildContext context, Group g) async {
    final c = TextEditingController();
    final ok = await _ask(context, 'Correo de Google a invitar', c,
        type: TextInputType.emailAddress);
    if (ok && c.text.contains('@')) Repo.addInvite(g.id, c.text);
  }

  Future<bool> _ask(BuildContext context, String title, TextEditingController c,
      {TextInputType? type}) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, keyboardType: type),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Aceptar')),
        ],
      ),
    );
    return r == true;
  }
}
